package com.cinemapp.security;

import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SecurityFeaturesTest {

    private static final String SECRET = "una-chiave-di-prova-lunga-almeno-32-caratteri";

    @Test
    void ilTokenPortaLaSuaVersione() {
        JwtService jwt = new JwtService(SECRET);
        UUID id = UUID.randomUUID();
        assertThat(jwt.parse(jwt.createToken(id, 3))).isEqualTo(new JwtService.Claims(id, 3));
        assertThat(jwt.parse(jwt.createToken(id)).version()).isZero();
    }

    // Orologio che si può spostare in avanti
    private static class MovableClock extends Clock {
        Instant now = Instant.parse("2026-10-12T10:00:00Z");
        @Override public ZoneOffset getZone() { return ZoneOffset.UTC; }
        @Override public Clock withZone(java.time.ZoneId zone) { return this; }
        @Override public Instant instant() { return now; }
    }

    @Test
    void dopoCinqueErroriLAccessoSiBloccaPerUnQuartoDora() {
        MovableClock clock = new MovableClock();
        LoginAttempts attempts = new LoginAttempts(clock);
        for (int i = 0; i < LoginAttempts.MAX_FAILURES; i++) {
            attempts.checkAllowed("Anna@Example.com");
            attempts.failed("anna@example.com");
        }
        assertThatThrownBy(() -> attempts.checkAllowed("anna@example.com"))
                .isInstanceOf(ResponseStatusException.class)
                .hasMessageContaining("Troppi tentativi");
        // Un'altra email non è toccata
        assertThatCode(() -> attempts.checkAllowed("bruno@example.com")).doesNotThrowAnyException();

        clock.now = clock.now.plus(LoginAttempts.WINDOW).plus(Duration.ofSeconds(1));
        assertThatCode(() -> attempts.checkAllowed("anna@example.com")).doesNotThrowAnyException();
    }

    @Test
    void unAccessoRiuscitoAzzeraGliErrori() {
        LoginAttempts attempts = new LoginAttempts();
        for (int i = 0; i < LoginAttempts.MAX_FAILURES - 1; i++) attempts.failed("anna@example.com");
        attempts.succeeded("anna@example.com");
        attempts.failed("anna@example.com");
        assertThatCode(() -> attempts.checkAllowed("anna@example.com")).doesNotThrowAnyException();
    }

    @Test
    void corsSoloPerLeOriginiAmmesse() {
        CorsSettings cors = new CorsSettings(
                "http://localhost:[*],http://192.168.*.*:[*],https://*.trycloudflare.com");
        assertThat(cors.isAllowed("http://localhost:5055")).isTrue();
        assertThat(cors.isAllowed("http://192.168.1.194:8080")).isTrue();
        assertThat(cors.isAllowed("https://abc-def.trycloudflare.com")).isTrue();
        assertThat(cors.isAllowed("https://sito-malevolo.com")).isFalse();
        assertThat(cors.isAllowed("http://trycloudflare.com.evil.com")).isFalse();
    }
}
