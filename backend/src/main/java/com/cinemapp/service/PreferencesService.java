package com.cinemapp.service;

import com.cinemapp.dto.user.PreferencesDto;
import com.cinemapp.entity.User;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

// Generi preferiti e titoli piaciuti / non piaciuti indicati dall'utente
@Service
@RequiredArgsConstructor
public class PreferencesService {

    private static final int MAX_ITEMS = 50;

    private final UserRepository userRepository;

    @Transactional(readOnly = true)
    public PreferencesDto get(UUID userId) {
        User user = find(userId);
        return new PreferencesDto(
                split(user.getFavoriteGenres()).stream().map(Integer::valueOf).toList(),
                split(user.getLikedSeeds()),
                split(user.getDislikedSeeds()),
                split(user.getSubscriptions()).stream().map(Integer::valueOf).toList());
    }

    @Transactional
    public PreferencesDto save(UUID userId, PreferencesDto prefs) {
        User user = find(userId);
        if (prefs.genreIds() != null) {
            user.setFavoriteGenres(prefs.genreIds().stream().limit(MAX_ITEMS)
                    .map(String::valueOf).collect(Collectors.joining(",")));
        }
        if (prefs.liked() != null) user.setLikedSeeds(joinKeys(prefs.liked()));
        if (prefs.disliked() != null) user.setDislikedSeeds(joinKeys(prefs.disliked()));
        if (prefs.providerIds() != null) {
            user.setSubscriptions(prefs.providerIds().stream().filter(java.util.Objects::nonNull)
                    .distinct().limit(MAX_ITEMS).map(String::valueOf).collect(Collectors.joining(",")));
        }
        userRepository.save(user);
        return get(userId);
    }

    // Accetta solo chiavi valide come "movie:123" o "tv:456"
    private String joinKeys(List<String> keys) {
        return keys.stream()
                .filter(k -> k != null && k.matches("(movie|tv):\\d+"))
                .distinct()
                .limit(MAX_ITEMS)
                .collect(Collectors.joining(","));
    }

    public static List<String> split(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        return Arrays.stream(raw.split(",")).filter(s -> !s.isBlank()).toList();
    }

    private User find(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }
}
