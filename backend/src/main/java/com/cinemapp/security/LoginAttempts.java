package com.cinemapp.security;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

// Limita i tentativi di accesso sbagliati per email, contro chi prova password a raffica:
// dopo MAX_FAILURES errori in WINDOW, l'email resta bloccata fino a quando il più vecchio scade
@Component
public class LoginAttempts {

    static final int MAX_FAILURES = 5;
    static final Duration WINDOW = Duration.ofMinutes(15);

    private final Map<String, Deque<Instant>> failures = new ConcurrentHashMap<>();
    private final Clock clock;

    public LoginAttempts() {
        this(Clock.systemUTC());
    }

    LoginAttempts(Clock clock) {
        this.clock = clock;
    }

    public void checkAllowed(String email) {
        Deque<Instant> recent = recent(email);
        if (recent.size() >= MAX_FAILURES) {
            long minutes = Math.max(1, Duration.between(clock.instant(), recent.peekFirst().plus(WINDOW)).toMinutes() + 1);
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                    "Troppi tentativi sbagliati. Riprova tra " + minutes + (minutes == 1 ? " minuto." : " minuti."));
        }
    }

    public void failed(String email) {
        failures.computeIfAbsent(key(email), k -> new ArrayDeque<>()).addLast(clock.instant());
    }

    public void succeeded(String email) {
        failures.remove(key(email));
    }

    // Tentativi sbagliati ancora dentro la finestra (quelli più vecchi vengono tolti)
    private Deque<Instant> recent(String email) {
        Deque<Instant> list = failures.getOrDefault(key(email), new ArrayDeque<>());
        Instant limit = clock.instant().minus(WINDOW);
        synchronized (list) {
            while (!list.isEmpty() && list.peekFirst().isBefore(limit)) list.removeFirst();
        }
        return list;
    }

    private static String key(String email) {
        return email == null ? "" : email.trim().toLowerCase();
    }
}
