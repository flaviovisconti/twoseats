package com.cinemapp.security;

import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

// La versione attuale dei token di ogni utente. Un token vale solo se ha la stessa versione:
// alzandola (cambio password, "esci da tutti i dispositivi") i token già dati non valgono più.
// Le versioni restano in memoria per non leggere il database a ogni richiesta
@Component
@RequiredArgsConstructor
public class TokenVersions {

    private final UserRepository userRepository;
    private final Map<UUID, Integer> cache = new ConcurrentHashMap<>();

    // Versione attuale, oppure vuoto se l'utente non esiste più
    public Optional<Integer> current(UUID userId) {
        Integer cached = cache.get(userId);
        if (cached != null) return Optional.of(cached);
        Optional<Integer> version = userRepository.findById(userId)
                .map(u -> u.getTokenVersion() == null ? 0 : u.getTokenVersion());
        version.ifPresent(v -> cache.put(userId, v));
        return version;
    }

    // Invalida tutti i token dell'utente e restituisce la nuova versione
    @Transactional
    public int bump(UUID userId) {
        var user = userRepository.findById(userId).orElseThrow();
        int next = (user.getTokenVersion() == null ? 0 : user.getTokenVersion()) + 1;
        user.setTokenVersion(next);
        userRepository.save(user);
        cache.put(userId, next);
        return next;
    }

    public void forget(UUID userId) {
        cache.remove(userId);
    }
}
