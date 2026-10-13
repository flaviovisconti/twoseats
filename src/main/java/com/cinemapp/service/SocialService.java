package com.cinemapp.service;

import com.cinemapp.dto.social.CommentDto;
import com.cinemapp.dto.social.CreateCommentRequest;
import com.cinemapp.dto.social.CreateLogPostRequest;
import com.cinemapp.dto.social.FeedPostDto;
import com.cinemapp.dto.social.FriendsFeedDto;
import com.cinemapp.dto.social.LikeResponse;
import com.cinemapp.dto.social.LogCount;
import com.cinemapp.dto.social.ProfileStatsDto;
import com.cinemapp.dto.social.UpdateLogRequest;
import com.cinemapp.dto.social.UserProfileDto;
import com.cinemapp.dto.social.YearRecapDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.Comment;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Notification;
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

import java.time.LocalDate;
import java.util.Comparator;
import java.time.LocalDateTime;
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
    private final NotificationService notificationService;
    private final FollowService followService;
    private final ModerationService moderationService;

    // ---------- Recensioni ----------

    // Recensioni di un singolo film o serie, per la sua scheda: prima quelle con più
    // interazioni (Mi piace + commenti); a parità, la più recente. La query le restituisce
    // già dalla più recente e l'ordinamento è stabile, quindi a parità resta quell'ordine
    @Transactional
    public List<FeedPostDto> getMediaReviews(String mediaType, String tmdbId, UUID viewerId) {
        String type = "tv".equals(mediaType) ? "tv" : "movie";
        // Le visioni scelte nel Match e non ancora votate non dicono niente sul titolo
        // ...né quelle di chi è bloccato (in un senso o nell'altro)
        Set<UUID> hidden = moderationService.hiddenFor(viewerId);
        List<MovieLog> logs = movieLogRepository.findByMedia(tmdbId, type).stream()
                .filter(l -> l.getRating() != null)
                .filter(l -> !hidden.contains(l.getUser().getId()))
                .toList();
        return toPosts(logs, viewerId).stream()
                .sorted(Comparator.comparingLong(
                        (FeedPostDto p) -> p.getLikeCount() + p.getCommentCount()).reversed())
                .toList();
    }

    // ---------- Feed "Amici" ----------

    static final int FEED_PAGE = 20;

    // Le visioni votate di chi segui (escluso chi è bloccato in un senso o nell'altro).
    // following = quante persone segui: l'app distingue "non segui nessuno" da "nessuna novità"
    @Transactional
    public FriendsFeedDto getFriendsFeed(UUID viewerId, LocalDateTime before) {
        Set<UUID> hidden = moderationService.hiddenFor(viewerId);
        Set<UUID> followed = new HashSet<>(followService.followedIds(viewerId));
        followed.removeAll(hidden);
        if (followed.isEmpty()) {
            return new FriendsFeedDto(List.of(), 0, false);
        }
        List<MovieLog> logs = movieLogRepository.findFriendsFeed(followed,
                before != null ? before : LocalDateTime.now().plusMinutes(1),
                org.springframework.data.domain.PageRequest.of(0, FEED_PAGE + 1));
        boolean hasMore = logs.size() > FEED_PAGE;
        List<MovieLog> page = hasMore ? logs.subList(0, FEED_PAGE) : logs;
        return new FriendsFeedDto(toPosts(page, viewerId), followed.size(), hasMore);
    }

    // ---------- Profilo ----------

    // viewerId è chi sta guardando il profilo (serve per likedByMe), userId è il proprietario
    @Transactional
    public UserProfileDto getUserProfile(UUID userId, UUID viewerId) {
        User user = findUser(userId);
        // Chi mi ha bloccato non ha più un profilo per me; chi ho bloccato sì, ma vuoto
        if (moderationService.hasBlocked(userId, viewerId)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Profilo non disponibile");
        }
        boolean blockedByMe = moderationService.hasBlocked(viewerId, userId);
        List<MovieLog> logs = blockedByMe ? List.of() : movieLogRepository.findDiaryByUserId(userId);
        List<FeedPostDto> posts = toPosts(logs, viewerId);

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

        // Sul profilo di un'altra persona: quanto i suoi voti somigliano ai miei
        Compatibility.Result compatibility = viewerId == null || viewerId.equals(userId)
                ? null
                : Compatibility.score(
                        Compatibility.latestRatings(movieLogRepository.findDiaryByUserId(viewerId)),
                        Compatibility.latestRatings(logs));

        return UserProfileDto.builder()
                .userId(user.getId())
                .username(user.getUsername())
                .avatarVersion(user.getAvatarVersion())
                .filmCount(filmCount)
                .logCount(posts.size())
                .reviewCount(reviewCount)
                .averageRating(averageRating)
                .likesReceived(likesReceived)
                .posts(posts)
                .watchlist(blockedByMe ? List.of() : watchlistService.getWatchlist(userId))
                .blockedByMe(blockedByMe)
                .followers(followService.followers(userId))
                .following(followService.following(userId))
                .followedByMe(followService.isFollowing(viewerId, userId))
                .stats(buildStats(logs))
                .compatibility(compatibility != null ? compatibility.percent() : null)
                .commonTitles(compatibility != null ? compatibility.common() : null)
                .build();
    }

    // Trasforma una lista di log nei post mostrati dall'app (usato da feed e profilo)
    private List<FeedPostDto> toPosts(List<MovieLog> logs, UUID currentUserId) {
        if (logs.isEmpty()) {
            return List.of();
        }

        // I log creati prima che salvassimo titolo e locandina vengono completati una volta sola
        for (MovieLog log : logs) {
            if (log.getMovieTitle() == null || log.getGenreIds() == null) {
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
        Set<UUID> followed = followService.followedIds(currentUserId);

        return logs.stream()
                .map(log -> {
                    Review review = reviewsByLog.get(log.getId());

                    return FeedPostDto.builder()
                            .logId(log.getId())
                            .userId(log.getUser().getId())
                            .username(log.getUser().getUsername())
                            .avatarVersion(log.getUser().getAvatarVersion())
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
                            .byFollowed(followed.contains(log.getUser().getId()))
                            .watchedWith(PreferencesService.split(log.getWatchedWith()))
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

    // Modifica di una propria visione: voto, recensione, spoiler, rewatch
    @Transactional
    public void updateLog(UUID logId, UUID userId, UpdateLogRequest request) {
        MovieLog log = findOwnLog(logId, userId);
        if (request.rating() != null) {
            if (request.rating() < 0.5 || request.rating() > 5) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Il voto va da 0,5 a 5");
            }
            log.setRating(request.rating());
        }
        if (request.isRewatch() != null) log.setIsRewatch(request.isRewatch());
        movieLogRepository.save(log);

        if (request.text() != null) {
            String text = request.text().trim();
            Review review = reviewRepository.findByLog(log).orElse(null);
            if (text.isEmpty()) {
                if (review != null) reviewRepository.delete(review);
            } else {
                if (review == null) review = Review.builder().log(log).build();
                review.setText(text);
                review.setHasSpoilers(Boolean.TRUE.equals(request.hasSpoilers()));
                reviewRepository.save(review);
            }
        }
    }

    // Toglie una visione dal proprio diario, con recensione, Mi piace, commenti e avvisi
    @Transactional
    public void deleteLog(UUID logId, UUID userId) {
        MovieLog log = findOwnLog(logId, userId);
        notificationService.deleteForLog(log);
        commentRepository.deleteByLog(log);
        postLikeRepository.deleteByLog(log);
        reviewRepository.findByLog(log).ifPresent(reviewRepository::delete);
        movieLogRepository.delete(log);
    }

    // ---------- Match ----------

    // "Lo guardiamo": il titolo entra nel diario di chi ha votato, senza voto,
    // e ognuno riceve un avviso per votarlo dopo la visione
    @Transactional
    public void recordMatchPick(List<User> viewers, User picker, String tmdbId, String mediaType) {
        String type = "tv".equals(mediaType) ? "tv" : "movie";
        LocalDate today = LocalDate.now();
        for (User viewer : viewers) {
            String others = viewers.stream()
                    .filter(v -> !v.getId().equals(viewer.getId()))
                    .map(User::getUsername)
                    .collect(Collectors.joining(","));

            MovieLog log = movieLogRepository.findDiaryByUserId(viewer.getId()).stream()
                    .filter(l -> l.getTmdbId().equals(tmdbId) && l.mediaTypeOrDefault().equals(type)
                            && today.equals(l.getWatchDate()))
                    .findFirst()
                    .orElseGet(() -> {
                        MovieLog created = MovieLog.builder()
                                .user(viewer)
                                .tmdbId(tmdbId)
                                .mediaType(type)
                                .watchDate(today)
                                .isRewatch(false)
                                .watchedWith(others.isEmpty() ? null : others)
                                .build();
                        fillMovieInfo(created);
                        return movieLogRepository.save(created);
                    });

            watchlistItemRepository.findByUserIdAndTmdbIdAndMediaType(viewer.getId(), tmdbId, type)
                    .ifPresent(watchlistItemRepository::delete);
            notificationService.notifySystem(viewer, picker, Notification.Type.MATCH_PICK, log,
                    null, null, null, others.isEmpty() ? null : others);
        }
    }

    // ---------- Riepilogo dell'anno ----------

    @Transactional
    public YearRecapDto getYearRecap(UUID userId, int year) {
        User user = findUser(userId);
        List<MovieLog> logs = movieLogRepository.findDiaryByUserId(userId).stream()
                .filter(l -> yearOf(l) == year)
                .toList();
        for (MovieLog log : logs) {
            if (log.getMovieTitle() == null || log.getGenreIds() == null) fillMovieInfo(log);
        }
        ProfileStatsDto stats = buildStats(logs);

        Double average = logs.stream().filter(l -> l.getRating() != null)
                .mapToDouble(MovieLog::getRating).average()
                .stream().map(a -> Math.round(a * 10) / 10.0).boxed().findFirst().orElse(null);
        long reviews = reviewRepository.findByLogIn(logs).stream()
                .filter(r -> r.getText() != null && !r.getText().isBlank())
                .count();

        // Mese con più visioni
        String[] labels = {"gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio",
                "agosto", "settembre", "ottobre", "novembre", "dicembre"};
        ProfileStatsDto.MonthCount busiest = logs.stream()
                .filter(l -> l.getWatchDate() != null)
                .collect(Collectors.groupingBy(l -> l.getWatchDate().getMonthValue(), Collectors.counting()))
                .entrySet().stream()
                .max(Map.Entry.<Integer, Long>comparingByValue().thenComparing(Map.Entry.comparingByKey()))
                .map(e -> new ProfileStatsDto.MonthCount(year + "-" + String.format("%02d", e.getKey()),
                        labels[e.getKey() - 1], e.getValue()))
                .orElse(null);

        List<YearRecapDto.RecapTitle> topRated = logs.stream()
                .filter(l -> l.getRating() != null && l.getPosterPath() != null)
                .filter(distinctBy(l -> l.mediaTypeOrDefault() + ":" + l.getTmdbId()))
                .sorted(Comparator.comparing(MovieLog::getRating).reversed())
                .limit(5)
                .map(this::toRecapTitle)
                .toList();
        YearRecapDto.RecapTitle first = logs.stream()
                .filter(l -> l.getWatchDate() != null)
                .min(Comparator.comparing(MovieLog::getWatchDate))
                .map(this::toRecapTitle)
                .orElse(null);

        return new YearRecapDto(
                year,
                user.getUsername(),
                logs.size(),
                (int) logs.stream().filter(l -> !"tv".equals(l.getMediaType())).map(MovieLog::getTmdbId).distinct().count(),
                (int) logs.stream().filter(l -> "tv".equals(l.getMediaType())).map(MovieLog::getTmdbId).distinct().count(),
                stats.totalMinutes(),
                average,
                (int) reviews,
                (int) logs.stream().filter(l -> l.getWatchedWith() != null).count(),
                stats.topGenres(),
                stats.topDirector(),
                busiest,
                topRated,
                first);
    }

    private static int yearOf(MovieLog log) {
        if (log.getWatchDate() != null) return log.getWatchDate().getYear();
        return log.getCreatedAt() != null ? log.getCreatedAt().getYear() : 0;
    }

    private YearRecapDto.RecapTitle toRecapTitle(MovieLog l) {
        return new YearRecapDto.RecapTitle(l.getTmdbId(), l.mediaTypeOrDefault(), l.getMovieTitle(),
                l.getPosterPath(), l.getRating(), l.getWatchDate() != null ? l.getWatchDate().toString() : null);
    }

    private static <T> java.util.function.Predicate<T> distinctBy(Function<T, String> key) {
        Set<String> seen = new HashSet<>();
        return item -> seen.add(key.apply(item));
    }

    // ---------- Mi piace ----------

    // Mettere like due volte non crea duplicati: la seconda volta non succede nulla
    @Transactional
    public LikeResponse likePost(UUID logId, UUID userId) {
        MovieLog log = findLog(logId);
        moderationService.requireNotBlocked(userId, log.getUser().getId());
        User user = findUser(userId);

        if (!postLikeRepository.existsByLogIdAndUserId(logId, userId)) {
            PostLike like = PostLike.builder()
                    .log(log)
                    .user(user)
                    .build();
            postLikeRepository.saveAndFlush(like);
            notificationService.notify(log.getUser(), user, Notification.Type.LIKE, log);
        }

        return getLikeStatus(logId, userId);
    }

    @Transactional
    public LikeResponse unlikePost(UUID logId, UUID userId) {
        MovieLog log = findLog(logId);
        postLikeRepository.findByLogIdAndUserId(logId, userId).ifPresent(like -> {
            postLikeRepository.delete(like);
            notificationService.removeLike(userId, log);
        });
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
    public List<CommentDto> getComments(UUID logId, UUID viewerId) {
        findLog(logId);
        Set<UUID> hidden = moderationService.hiddenFor(viewerId);
        return commentRepository.findByLogIdWithUser(logId).stream()
                .filter(c -> !hidden.contains(c.getUser().getId()))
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
        moderationService.requireNotBlocked(user.getId(), log.getUser().getId());

        Comment comment = Comment.builder()
                .log(log)
                .user(user)
                .text(text)
                .build();

        CommentDto saved = toCommentDto(commentRepository.save(comment));
        notificationService.notify(log.getUser(), user, Notification.Type.COMMENT, log);
        return saved;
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

    // Titolo, locandina e dati per le statistiche (generi, regista, durata), presi una volta sola
    private void fillMovieInfo(MovieLog log) {
        String type = log.mediaTypeOrDefault();
        TmdbMovieDto media = tmdbService.findMediaSafely(type, log.getTmdbId());
        if (media == null) return;

        boolean isTv = "tv".equals(type);
        log.setMovieTitle(isTv ? media.getName() : media.getTitle());
        log.setPosterPath(media.getPosterPath());
        log.setGenreIds(media.getGenres() == null ? "" : media.getGenres().stream()
                .map(g -> String.valueOf(g.getId()))
                .collect(Collectors.joining(",")));

        if (isTv) {
            log.setDirector(media.getCreatedBy() == null || media.getCreatedBy().isEmpty()
                    ? null : media.getCreatedBy().get(0).getName());
        } else {
            log.setRuntimeMinutes(media.getRuntime());
            log.setDirector(tmdbService.getDirector(log.getTmdbId()));
        }
    }

    // Statistiche dal diario: ore viste, generi preferiti, visioni per mese, regista più visto
    private ProfileStatsDto buildStats(List<MovieLog> logs) {
        long minutes = logs.stream()
                .filter(l -> l.getRuntimeMinutes() != null)
                .mapToLong(MovieLog::getRuntimeMinutes)
                .sum();

        Map<Long, String> genreNames = new java.util.HashMap<>();
        tmdbService.getGenres("movie").forEach(g -> genreNames.put(g.getId(), g.getName()));
        tmdbService.getGenres("tv").forEach(g -> genreNames.putIfAbsent(g.getId(), g.getName()));

        Map<String, Long> genreCounts = new java.util.HashMap<>();
        for (MovieLog l : logs) {
            if (l.getGenreIds() == null || l.getGenreIds().isBlank()) continue;
            for (String id : l.getGenreIds().split(",")) {
                String name = genreNames.get(Long.valueOf(id));
                if (name != null) genreCounts.merge(name, 1L, Long::sum);
            }
        }
        List<ProfileStatsDto.NamedCount> topGenres = genreCounts.entrySet().stream()
                .sorted(Map.Entry.<String, Long>comparingByValue().reversed().thenComparing(Map.Entry.comparingByKey()))
                .limit(3)
                .map(e -> new ProfileStatsDto.NamedCount(e.getKey(), e.getValue()))
                .toList();

        // Ultimi 6 mesi, compreso quello in corso, dal più vecchio
        String[] labels = {"gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"};
        java.time.YearMonth now = java.time.YearMonth.now();
        List<ProfileStatsDto.MonthCount> months = new java.util.ArrayList<>();
        for (int i = 5; i >= 0; i--) {
            java.time.YearMonth month = now.minusMonths(i);
            long count = logs.stream()
                    .filter(l -> l.getWatchDate() != null && java.time.YearMonth.from(l.getWatchDate()).equals(month))
                    .count();
            months.add(new ProfileStatsDto.MonthCount(month.toString(), labels[month.getMonthValue() - 1], count));
        }

        ProfileStatsDto.NamedCount topDirector = logs.stream()
                .filter(l -> l.getDirector() != null && !"tv".equals(l.getMediaType()))
                .collect(Collectors.groupingBy(MovieLog::getDirector, Collectors.counting()))
                .entrySet().stream()
                .filter(e -> e.getValue() >= 2)
                .max(Map.Entry.<String, Long>comparingByValue().thenComparing(Map.Entry.comparingByKey()))
                .map(e -> new ProfileStatsDto.NamedCount(e.getKey(), e.getValue()))
                .orElse(null);

        return new ProfileStatsDto(minutes, topGenres, months, topDirector);
    }

    private MovieLog findOwnLog(UUID logId, UUID userId) {
        MovieLog log = findLog(logId);
        if (!log.getUser().getId().equals(userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Puoi modificare solo il tuo diario");
        }
        return log;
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
                .avatarVersion(comment.getUser().getAvatarVersion())
                .text(comment.getText())
                .createdAt(comment.getCreatedAt())
                .build();
    }
}
