package com.cinemapp.service;

import com.cinemapp.dto.social.FeedPostDto;
import com.cinemapp.dto.social.LogCount;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.User;
import com.cinemapp.repository.CommentRepository;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.PostLikeRepository;
import com.cinemapp.repository.ReviewRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class SocialServiceReviewsTest {

    private final MovieLogRepository logs = mock(MovieLogRepository.class);
    private final ReviewRepository reviews = mock(ReviewRepository.class);
    private final PostLikeRepository likes = mock(PostLikeRepository.class);
    private final CommentRepository comments = mock(CommentRepository.class);
    private final FollowService follows = mock(FollowService.class);

    private final SocialService service = new SocialService(logs, reviews, mock(UserRepository.class), likes,
            comments, mock(TmdbService.class), mock(WatchlistItemRepository.class),
            mock(WatchlistService.class), mock(NotificationService.class), follows,
            mock(ModerationService.class));

    private MovieLog log(String name, int minutesAgo) {
        User author = User.builder().id(UUID.randomUUID()).username(name).build();
        return MovieLog.builder()
                .id(UUID.randomUUID())
                .user(author)
                .tmdbId("27205")
                .mediaType("movie")
                .movieTitle("Inception")   // già completati: nessuna chiamata a TMDB
                .genreIds("878")
                .createdAt(LocalDateTime.now().minusMinutes(minutesAgo))
                .rating(4.0)
                .build();
    }

    @Test
    void leRecensioniConPiuInterazioniVengonoPrima() {
        // La query le restituisce dalla più recente
        MovieLog recente = log("recente", 1);      // 0 interazioni
        MovieLog popolare = log("popolare", 60);   // 3 like + 2 commenti = 5
        MovieLog media = log("media", 30);         // 4 like = 4
        MovieLog pari = log("pari", 90);           // 2 like + 2 commenti = 4, più vecchia di "media"

        when(logs.findByMedia("27205", "movie")).thenReturn(List.of(recente, media, popolare, pari));
        when(reviews.findByLogIn(any())).thenReturn(List.of());
        when(likes.countByLogs(any())).thenReturn(List.of(
                new LogCount(popolare.getId(), 3L), new LogCount(media.getId(), 4L), new LogCount(pari.getId(), 2L)));
        when(comments.countByLogs(any())).thenReturn(List.of(
                new LogCount(popolare.getId(), 2L), new LogCount(pari.getId(), 2L)));
        when(likes.findLikedLogIds(any(), anyCollection())).thenReturn(List.of());
        when(follows.followedIds(any())).thenReturn(Set.of());

        List<String> order = service.getMediaReviews("movie", "27205", UUID.randomUUID()).stream()
                .map(FeedPostDto::getUsername)
                .toList();

        // A parità (media e pari, 4 interazioni) resta prima la più recente
        assertThat(order).containsExactly("popolare", "media", "pari", "recente");
    }
}
