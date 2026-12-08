package com.cinemapp.security;

import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Component;

// Le password si salvano solo come hash BCrypt, mai in chiaro
@Component
public class PasswordHasher {

    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

    public String hash(String rawPassword) {
        return encoder.encode(rawPassword);
    }

    public boolean matches(String rawPassword, String stored) {
        if (rawPassword == null || stored == null) return false;
        if (isHash(stored)) return encoder.matches(rawPassword, stored);
        // Account creati prima di BCrypt: la password è ancora in chiaro.
        // Chi chiama, se corrisponde, deve sostituirla subito con l'hash (vedi needsUpgrade)
        return java.security.MessageDigest.isEqual(rawPassword.getBytes(), stored.getBytes());
    }

    public boolean needsUpgrade(String stored) {
        return !isHash(stored);
    }

    private boolean isHash(String stored) {
        return stored.startsWith("$2a$") || stored.startsWith("$2b$") || stored.startsWith("$2y$");
    }
}
