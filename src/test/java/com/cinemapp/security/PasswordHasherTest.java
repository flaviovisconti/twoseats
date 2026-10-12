package com.cinemapp.security;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class PasswordHasherTest {

    private final PasswordHasher hasher = new PasswordHasher();

    @Test
    void lHashNonContieneLaPasswordEDiversoOgniVolta() {
        String first = hasher.hash("segreta123");
        String second = hasher.hash("segreta123");

        assertThat(first).doesNotContain("segreta123").startsWith("$2");
        assertThat(first).isNotEqualTo(second); // sale casuale
        assertThat(hasher.matches("segreta123", first)).isTrue();
        assertThat(hasher.matches("sbagliata", first)).isFalse();
        assertThat(hasher.needsUpgrade(first)).isFalse();
    }

    @Test
    void lePasswordVecchieInChiaroFunzionanoMaVannoConvertite() {
        assertThat(hasher.matches("vecchia", "vecchia")).isTrue();
        assertThat(hasher.matches("altra", "vecchia")).isFalse();
        assertThat(hasher.needsUpgrade("vecchia")).isTrue();
    }
}
