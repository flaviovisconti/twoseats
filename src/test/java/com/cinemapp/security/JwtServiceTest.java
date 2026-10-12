package com.cinemapp.security;

import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class JwtServiceTest {

    private final JwtService jwt = new JwtService("una-chiave-di-prova-lunga-almeno-32-caratteri");

    @Test
    void ilTokenRestituisceLoStessoUtente() {
        UUID userId = UUID.randomUUID();
        assertThat(jwt.verify(jwt.createToken(userId))).isEqualTo(userId);
    }

    @Test
    void unTokenModificatoVieneRifiutato() {
        String token = jwt.createToken(UUID.randomUUID());
        String[] parts = token.split("\\.");
        // Payload di un altro utente con la firma originale
        String forged = parts[0] + "." + new JwtService("una-chiave-di-prova-lunga-almeno-32-caratteri")
                .createToken(UUID.randomUUID()).split("\\.")[1] + "." + parts[2];

        assertThatThrownBy(() -> jwt.verify(forged)).isInstanceOf(JwtService.InvalidTokenException.class);
    }

    @Test
    void unTokenFirmatoConUnAltraChiaveVieneRifiutato() {
        String other = new JwtService("un-altra-chiave-segreta-diversa-di-32-caratteri").createToken(UUID.randomUUID());
        assertThatThrownBy(() -> jwt.verify(other)).isInstanceOf(JwtService.InvalidTokenException.class);
    }

    @Test
    void testoCasualeVieneRifiutato() {
        assertThatThrownBy(() -> jwt.verify("non-un-token")).isInstanceOf(JwtService.InvalidTokenException.class);
        assertThatThrownBy(() -> jwt.verify(null)).isInstanceOf(JwtService.InvalidTokenException.class);
    }

    @Test
    void unaChiaveTroppoCortaNonVieneAccettata() {
        assertThatThrownBy(() -> new JwtService("corta")).isInstanceOf(IllegalStateException.class);
    }
}
