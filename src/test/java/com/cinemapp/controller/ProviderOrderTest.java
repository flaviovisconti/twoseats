package com.cinemapp.controller;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class ProviderOrderTest {

    @Test
    void lePiattaformeItalianeVengonoPrimaDelleAltre() {
        assertThat(HomeController.italianRank("Netflix")).isLessThan(HomeController.italianRank("Disney Plus"));
        assertThat(HomeController.italianRank("Rai Play")).isLessThan(HomeController.italianRank("Sun Nxt"));
        assertThat(HomeController.italianRank("Apple TV Plus")).isLessThan(HomeController.italianRank("Plex"));
        assertThat(HomeController.italianRank("Now TV")).isLessThan(HomeController.italianRank("Jolt Film"));
        // "Now" non deve prendere nomi che lo contengono soltanto
        assertThat(HomeController.italianRank("Knowledge TV")).isEqualTo(HomeController.italianRank("Plex"));
    }
}
