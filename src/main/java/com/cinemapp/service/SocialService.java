package com.cinemapp.service;

import com.cinemapp.dto.social.CommentDto;
import com.cinemapp.dto.social.CreateCommentRequest;
import com.cinemapp.dto.social.CreateLogPostRequest;
import com.cinemapp.dto.social.FeedPostDto;
import com.cinemapp.dto.social.LikeResponse;
import com.cinemapp.dto.social.LogCount;
import com.cinemapp.dto.social.UserProfileDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.Comment;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.PostLike;
import com.cinemapp.entity.Review;
import com.cinemapp.entity.User;
import com.cinemapp.repository.CommentRepository;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.PostLikeRepository;
import com.cinemapp.repository.ReviewRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.OptionalDouble;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class SocialService {

    private static final int MAX_COMMENT_LENGTH = 1000;

    private final MovieLogRepository movieLogRepository;
    private final ReviewRepository reviewRepository;
    private final UserRepository userRepository;
    private final PostLikeRepository postLikeRepository;
    private final CommentRepository commentRepository;
    private final TmdbService tmdbService;
    private final WatchlistItemRepository watchlistItemRepository;
    private final WatchlistService watchlistService;

    // ---------- Feed ----------

    // currentUserId è opzionale: serve solo per calcolare likedByMe
    @Transactional
    public List<FeedPostDto> getFeed(UUID currentUserId) {
        return toPosts(movieLogRepository.findFeed(), currentUserId);
    }

    // Recensioni di un singolo film o serie, per la sua scheda: prima quelle con più
    // interazioni (Mi piace + commenti); a parità, la più recente. La query le restituisce
    // già dalla più recente e l'ordinamento è stabile, quindi a parità resta quell'ordine
    @Transactional
    public List<FeedPostDto> getMediaReviews(String mediaType, String tmdbId, UUID viewerId) {
        String type = "tv".equals(mediaType) ? "tv" : "movie";
        return toPosts(movieLogRepository.findByMedia(tmdbId, type), viewerId).stream()
                .sorted(Comparator.comparingLong(
                        (FeedPostDto p) -> p.getLikeCount() + p.getCommentCount()).reversed())
                .toList();
    }

    // ---------- Profilo ----------

    // viewerId è chi sta guardando il profilo (serve per likedByMe), userId è il proprietario
    @Transactional
    public UserProfileDto getUserProfile(UUID userId, UUID viewerId) {
        User user = findUser(userId);
        List<FeedPostDto> posts = toPosts(movieLogRepository.findDiaryByUserId(userId), viewerId);

        int filmCount = (int) posts.stream().map(FeedPostDto::getTmdbId).distinct().count();
        int reviewCount = (int) posts.stream()
                .filter(p -> p.getReviewText() != null && !p.getReviewText().isBlank())
                .count();
        long likesReceived = posts.stream().mapToLong(FeedPostDto::getLikeCount).sum();

        OptionalDouble average = posts.stream()
                .filter(p -> p.getRating() != null)
                .mapToDouble(FeedPostDto::getRating)
                .average();
        // Arrotondo a un decimale (es. 3.67 -> 3.7)
        Double averageRating = average.isPresent()
                ? Math.round(average.getAsDouble() * 10) / 10.0
                : null;

        return UserProfileDto.builder()
                .userId(user.getId())
                .username(user.getUsername())
                .filmCount(filmCount)
                .logCount(posts.size())
                .reviewCount(reviewCount)
                .averageRating(averageRating)
                .likesReceived(likesReceived)
                .posts(posts)
                .watchlist(watchlistService.getWatchlist(userId))
                .build();
    }

    // Trasforma una lista di log nei post mostrati dall'app (usato da feed e profilo)
    private List<FeedPostDto> toPosts(List<MovieLog> logs, UUID currentUserId) {
        if (logs.isEmpty()) {
            return List.of();
        }

        // I log creati prima che salvassimo titolo e locandina vengono completati una volta sola
        for (MovieLog log : logs) {
            if (log.getMovieTitle() == null) {
                fillMovieInfo(log);
            }
        }

        // Una query per tipo di dato (recensioni, like, commenti) invece di una per ogni post
        Map<UUID, Review> reviewsByLog = reviewRepository.findByLogIn(logs).stream()
                .collect(Collectors.toMap(r -> r.getLog().getId(), Function.identity()));
        Map<UUID, Long> likeCounts = toMap(postLikeRepository.countByLogs(logs));
        Map<UUID, Long> commentCounts = toMap(commentRepository.countByLogs(logs));
        Set<UUID> likedByMe = currentUserId == null
                ? Set.of()
                : new HashSet<>(postLikeRepository.findLikedLogIds(currentUserId, logs));

        return logs.stream()
                .map(log -> {
                    Review review = reviewsByLog.get(log.getId());

                    return FeedPostDto.builder()
                            .logId(log.getId())
                            .userId(log.getUser().getId())
                            .username(log.getUser().getUsername())
                            .tmdbId(log.getTmdbId())
                            .mediaType(log.mediaTypeOrDefault())
                            .movieTitle(log.getMovieTitle())
                            .posterPath(log.getPosterPath())
                            .rating(log.getRating())
                            .reviewText(review != null ? review.getText() : null)
                            .watchDate(log.getWatchDate())
                            .createdAt(log.getCreatedAt())
                            .isRewatch(log.getIsRewatch())
                            .hasSpoilers(review != null ? review.getHasSpoilers() : null)
                            .likeCount(likeCounts.getOrDefault(log.getId(), 0L))
                            .commentCount(commentCounts.getOrDefault(log.getId(), 0L))
                            .likedByMe(likedByMe.contains(log.getId()))
                            .build();
                })
                .collect(Collectors.toList());
    }

    @Transactional
    public void createLogPost(CreateLogPostRequest request) {
        User user = findUser(request.getUserId());

        MovieLog log = MovieLog.builder()
                .user(user)
                .tmdbId(request.getTmdbId())
                .mediaType("tv".equals(request.getMediaType()) ? "tv" : "movie")
                .watchDate(request.getWatchDate())
                .rating(request.getRating())
                .isRewatch(request.getIsRewatch())
                .build();
        fillMovieInfo(log);

        MovieLog savedLog = movieLogRepository.save(log);

        // Visto: non è più "da vedere"
        watchlistItemRepository
                .findByUserIdAndTmdbIdAndMediaType(user.getId(), log.getTmdbId(), log.mediaTypeOrDefault())
                .ifPresent(watchlistItemRepository::delete);

        if (request.getText() != null && !request.getText().isBlank()) {
            Review review = Review.builder()
                    .log(savedLog)
                    .text(request.getText())
                    .hasSpoilers(request.getHasSpoilers())
                    .build();

            reviewRepository.save(review);
        }
    }

    // ---------- Mi piace ----------

    // Mettere like due volte non crea duplicati: la seconda volta non succede nulla
    @Transactional
    public LikeResponse likePost(UUID logId, UUID userId) {
        MovieLog log = findLog(logId);
        User user = findUser(userId);

        if (!postLikeRepository.existsByLogIdAndUserId(logId, userId)) {
            PostLike like = PostLike.builder()
                    .log(log)
                    .user(user)
                    .build();
            postLikeRepository.saveAndFlush(like);
        }

        return getLikeStatus(logId, userId);
    }

    @Transactional
    public LikeResponse unlikePost(UUID logId, UUID userId) {
        findLog(logId);
        postLikeRepository.findByLogIdAndUserId(logId, userId)
                .ifPresent(postLikeRepository::delete);
        postLikeRepository.flush();

        return getLikeStatus(logId, userId);
    }

    @Transactional(readOnly = true)
    public LikeResponse getLikeStatus(UUID logId, UUID userId) {
        return LikeResponse.builder()
                .logId(logId)
                .likeCount(postLikeRepository.countByLogId(logId))
                .likedByMe(userId != null && postLikeRepository.existsByLogIdAndUserId(logId, userId))
                .build();
    }

    // ---------- Commenti ----------

    @Transactional(readOnly = true)
    public List<CommentDto> getComments(UUID logId) {
        findLog(logId);
        return commentRepository.findByLogIdWithUser(logId).stream()
                .map(this::toCommentDto)
                .collect(Collectors.toList());
    }

    @Transactional
    public CommentDto addComment(UUID logId, CreateCommentRequest request) {
        String text = request.getText() == null ? "" : request.getText().trim();
        if (text.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Il commento non può essere vuoto");
        }
        if (text.length() > MAX_COMMENT_LENGTH) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Il commento può avere al massimo " + MAX_COMMENT_LENGTH + " caratteri");
        }

        MovieLog log = findLog(logId);
        User user = findUser(request.getUserId());

        Comment comment = Comment.builder()
                .log(log)
                .user(user)
                .text(text)
                .build();

        return toCommentDto(commentRepository.save(comment));
    }

    // Solo l'autore può cancellare il proprio commento
    @Transactional
    public void deleteComment(UUID commentId, UUID userId) {
        Comment comment = commentRepository.findById(commentId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Commento non trovato"));

        if (!comment.getUser().getId().equals(userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Puoi cancellare solo i tuoi commenti");
        }

        commentRepository.delete(comment);
    }

    // ---------- Metodi di supporto ----------

    private void fillMovieInfo(MovieLog log) {
        String type = log.mediaTypeOrDefault();
        TmdbMovieDto media = tmdbService.findMediaSafely(type, log.getTmdbId());
        if (media != null) {
            log.setMovieTitle("tv".equals(type) ? media.getName() : media.getTitle());
            log.setPosterPath(media.getPosterPath());
        }
    }

    private MovieLog findLog(UUID logId) {
        return movieLogRepository.findById(logId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Post non trovato"));
    }

    private User findUser(UUID userId) {
        if (userId == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "userId mancante");
        }
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }

    private Map<UUID, Long> toMap(List<LogCount> counts) {
        return counts.stream().collect(Collectors.toMap(LogCount::logId, LogCount::count));
    }

    private CommentDto toCommentDto(Comment comment) {
        return CommentDto.builder()
                .id(comment.getId())
                .logId(comment.getLog().getId())
                .userId(comment.getUser().getId())
                .username(comment.getUser().getUsername())
                .text(comment.getText())
                .createdAt(comment.getCreatedAt())
                .build();
    }
}
