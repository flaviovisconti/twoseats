package com.cinemapp.service;

import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Review;
import com.cinemapp.entity.User;
import com.cinemapp.repository.BlockRepository;
import com.cinemapp.repository.CommentRepository;
import com.cinemapp.repository.FollowRepository;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.PostLikeRepository;
import com.cinemapp.repository.ReviewRepository;
import com.cinemapp.repository.SeriesProgressRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import com.cinemapp.security.PasswordHasher;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDateTime;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

// L'account dell'utente: esportazione dei dati e cancellazione definitiva (GDPR, regole degli store)
@Service
@RequiredArgsConstructor
public class AccountService {

    private final UserRepository userRepository;
    private final MovieLogRepository movieLogRepository;
    private final ReviewRepository reviewRepository;
    private final CommentRepository commentRepository;
    private final PostLikeRepository postLikeRepository;
    private final FollowRepository followRepository;
    private final WatchlistItemRepository watchlistItemRepository;
    private final SeriesProgressRepository seriesProgressRepository;
    private final BlockRepository blockRepository;
    private final PasswordHasher passwordHasher;
    private final com.cinemapp.security.TokenVersions tokenVersions;
    private final JdbcTemplate jdbc;

    // Tutti i dati dell'utente in un unico documento leggibile
    @Transactional(readOnly = true)
    public Map<String, Object> export(UUID userId) {
        User user = find(userId);
        List<MovieLog> diary = movieLogRepository.findDiaryByUserId(userId);
        Map<UUID, Review> reviews = reviewRepository.findByLogIn(diary).stream()
                .collect(Collectors.toMap(r -> r.getLog().getId(), Function.identity()));

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("esportatoIl", LocalDateTime.now().toString());
        data.put("account", Map.of("username", user.getUsername(), "email", user.getEmail()));
        data.put("preferenze", mapOf(
                "generiPreferiti", PreferencesService.split(user.getFavoriteGenres()),
                "titoliPiaciuti", PreferencesService.split(user.getLikedSeeds()),
                "titoliNonPiaciuti", PreferencesService.split(user.getDislikedSeeds()),
                "abbonamenti", PreferencesService.split(user.getSubscriptions())));
        data.put("diario", diary.stream().map(l -> {
            Review r = reviews.get(l.getId());
            return mapOf(
                    "titolo", l.getMovieTitle(),
                    "tipo", l.mediaTypeOrDefault(),
                    "tmdbId", l.getTmdbId(),
                    "dataVisione", l.getWatchDate() == null ? null : l.getWatchDate().toString(),
                    "voto", l.getRating(),
                    "rivisto", l.getIsRewatch(),
                    "recensione", r == null ? null : r.getText(),
                    "spoiler", r == null ? null : r.getHasSpoilers(),
                    "sceltoNelMatchCon", PreferencesService.split(l.getWatchedWith()),
                    "pubblicatoIl", l.getCreatedAt() == null ? null : l.getCreatedAt().toString());
        }).toList());
        data.put("commenti", commentRepository.findByAuthor(userId).stream().map(c -> mapOf(
                "testo", c.getText(),
                "sullaRecensioneDi", c.getLog().getMovieTitle(),
                "scrittoIl", c.getCreatedAt() == null ? null : c.getCreatedAt().toString())).toList());
        data.put("miPiace", postLikeRepository.findByLiker(userId).stream()
                .map(pl -> pl.getLog().getMovieTitle()).toList());
        data.put("daVedere", watchlistItemRepository.findByUserIdOrderByAddedAtDesc(userId).stream()
                .map(w -> mapOf("titolo", w.getTitle(), "tipo", w.getMediaType(), "tmdbId", w.getTmdbId())).toList());
        data.put("serie", seriesProgressRepository.findByUserIdOrderByUpdatedAtDesc(userId).stream()
                .map(p -> mapOf("titolo", p.getTitle(), "stagione", p.getLastSeason(), "episodio", p.getLastEpisode()))
                .toList());
        data.put("segui", followRepository.findFollowingNames(userId));
        data.put("follower", followRepository.findFollowerNames(userId));
        data.put("bloccati", blockRepository.findByBlocker(userId).stream()
                .map(b -> b.getBlocked().getUsername()).toList());
        return data;
    }

    // Cancella l'account e tutto ciò che contiene: diario, recensioni, commenti, Mi piace, liste,
    // stanze del Match create, follow, blocchi, notifiche. Le segnalazioni restano senza autore
    @Transactional
    public void delete(UUID userId, String password) {
        User user = find(userId);
        if (password == null || !passwordHasher.matches(password, user.getPassword())) {
            // 400 e non 401: per l'app un 401 vuol dire "sessione scaduta" e farebbe uscire
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Password non corretta");
        }

        // Il suo nome sparisce da "Scelto nel Match con..." nei diari degli altri
        for (MovieLog log : movieLogRepository.findByWatchedWithContaining(user.getUsername())) {
            if (log.getUser().getId().equals(userId)) continue;
            String rest = Arrays.stream(log.getWatchedWith().split(","))
                    .filter(n -> !n.equals(user.getUsername()))
                    .collect(Collectors.joining(","));
            log.setWatchedWith(rest.isEmpty() ? null : rest);
            movieLogRepository.save(log);
        }
        movieLogRepository.flush();

        String logs = "SELECT id FROM movie_logs WHERE user_id = ?";
        String rooms = "SELECT id FROM match_sessions WHERE user1_id = ?";
        jdbc.update("DELETE FROM notifications WHERE recipient_id = ? OR actor_id = ? OR log_id IN (" + logs + ")",
                userId, userId, userId);
        jdbc.update("DELETE FROM post_comments WHERE user_id = ? OR log_id IN (" + logs + ")", userId, userId);
        jdbc.update("DELETE FROM post_likes WHERE user_id = ? OR log_id IN (" + logs + ")", userId, userId);
        jdbc.update("DELETE FROM reviews WHERE log_id IN (" + logs + ")", userId);
        jdbc.update("DELETE FROM movie_logs WHERE user_id = ?", userId);
        jdbc.update("DELETE FROM follows WHERE follower_id = ? OR followed_id = ?", userId, userId);
        jdbc.update("DELETE FROM blocks WHERE blocker_id = ? OR blocked_id = ?", userId, userId);
        jdbc.update("DELETE FROM watchlist_items WHERE user_id = ?", userId);
        jdbc.update("DELETE FROM series_progress WHERE user_id = ?", userId);
        jdbc.update("UPDATE reports SET reporter_id = NULL WHERE reporter_id = ?", userId);
        jdbc.update("DELETE FROM match_swipes WHERE user_id = ? OR session_id IN (" + rooms + ")", userId, userId);
        jdbc.update("DELETE FROM match_members WHERE user_id = ? OR session_id IN (" + rooms + ")", userId, userId);
        // Colonna delle prime versioni del Match (stanze a due): c'è solo nei database creati allora
        if (columnExists("match_sessions", "user2_id")) {
            jdbc.update("UPDATE match_sessions SET user2_id = NULL WHERE user2_id = ?", userId);
        }
        jdbc.update("DELETE FROM match_sessions WHERE user1_id = ?", userId);
        jdbc.update("DELETE FROM email_tokens WHERE user_id = ?", userId);
        jdbc.update("DELETE FROM user_avatars WHERE user_id = ?", userId);
        jdbc.update("DELETE FROM users WHERE id = ?", userId);
        // I token dell'account cancellato non devono più valere
        tokenVersions.forget(userId);
    }

    private boolean columnExists(String table, String column) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM information_schema.columns WHERE table_name = ? AND column_name = ?",
                Integer.class, table, column);
        return count != null && count > 0;
    }

    // Map.of non accetta valori null: qui servono (es. un voto mancante)
    private static Map<String, Object> mapOf(Object... pairs) {
        Map<String, Object> map = new LinkedHashMap<>();
        for (int i = 0; i < pairs.length; i += 2) map.put((String) pairs[i], pairs[i + 1]);
        return map;
    }

    private User find(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }
}
