package com.cinemapp.service;

import com.cinemapp.dto.series.SeriesProgressDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
import com.cinemapp.dto.tmdb.TmdbSeasonDto;
import com.cinemapp.entity.SeriesProgress;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

// Compatibilità, avanzamento delle serie, avvisi di disponibilità, umori
class NewFeaturesTest {

    @Test
    void compatibilitaDaiVotiInComune() {
        Map<String, Double> me = Map.of("movie:1", 5.0, "movie:2", 4.0, "movie:3", 1.0, "movie:9", 3.0);
        Map<String, Double> same = Map.of("movie:1", 5.0, "movie:2", 4.0, "movie:3", 1.0);
        Map<String, Double> opposite = Map.of("movie:1", 0.5, "movie:2", 0.5, "movie:3", 5.0);

        assertThat(Compatibility.score(me, same).percent()).isEqualTo(100);
        assertThat(Compatibility.score(me, same).common()).isEqualTo(3);
        assertThat(Compatibility.score(me, opposite).percent()).isLessThan(20);
    }

    @Test
    void conPochiTitoliInComuneLaCompatibilitaNonSiCalcola() {
        Map<String, Double> me = Map.of("movie:1", 5.0, "movie:2", 4.0);
        assertThat(Compatibility.score(me, me).percent()).isNull();
    }

    private SeriesProgressDto.SeasonDto season(int n, int episodes) {
        return new SeriesProgressDto.SeasonDto(n, "Stagione " + n, episodes);
    }

    private SeriesProgress progress(int season, int episode) {
        return SeriesProgress.builder().lastSeason(season).lastEpisode(episode).build();
    }

    @Test
    void ilProssimoEpisodioPassaAllaStagioneDopo() {
        List<SeriesProgressDto.SeasonDto> seasons = List.of(season(1, 8), season(2, 10));

        SeriesProgress middle = progress(1, 3);
        SeriesService.applyNext(middle, seasons);
        assertThat(middle.getNextSeason()).isEqualTo(1);
        assertThat(middle.getNextEpisode()).isEqualTo(4);

        SeriesProgress endOfSeason = progress(1, 8);
        SeriesService.applyNext(endOfSeason, seasons);
        assertThat(endOfSeason.getNextSeason()).isEqualTo(2);
        assertThat(endOfSeason.getNextEpisode()).isEqualTo(1);

        SeriesProgress caughtUp = progress(2, 10);
        SeriesService.applyNext(caughtUp, seasons);
        assertThat(caughtUp.isCaughtUp()).isTrue();
    }

    @Test
    void contanoSoloGliEpisodiGiaUsciti() {
        TmdbMovieDto series = new TmdbMovieDto();
        series.setSeasons(List.of(
                new TmdbSeasonDto("Speciali", 0, 3, null, "2020-01-01"),
                new TmdbSeasonDto("Stagione 1", 1, 8, null, "2021-01-01"),
                new TmdbSeasonDto("Stagione 2", 2, 10, null, "2024-01-01"),
                new TmdbSeasonDto("Stagione 3", 3, 8, null, "2099-01-01")));
        series.setLastEpisodeToAir(new TmdbSeasonDto(null, 2, null, 6, "2024-02-05"));

        List<SeriesProgressDto.SeasonDto> aired = SeriesService.airedSeasons(series);

        assertThat(aired).extracting(SeriesProgressDto.SeasonDto::number).containsExactly(1, 2);
        assertThat(aired.get(1).episodes()).isEqualTo(6);
    }

    private TmdbNamedDto provider(long id, String name) {
        TmdbNamedDto p = new TmdbNamedDto();
        p.setProviderId(id);
        p.setProviderName(name);
        return p;
    }

    @Test
    void lAvvisoArrivaSoloPerUnAbbonamentoNuovo() {
        List<TmdbNamedDto> now = List.of(provider(337, "Disney Plus"), provider(8, "Netflix"));
        List<String> subscriptions = List.of("8");

        // Primo controllo: nessun avviso, si memorizza la situazione
        assertThat(DailyChecksService.newlyIncluded(null, now, subscriptions)).isNull();
        // Netflix è appena arrivato
        assertThat(DailyChecksService.newlyIncluded("337", now, subscriptions)).isEqualTo("Netflix");
        // Netflix c'era già
        assertThat(DailyChecksService.newlyIncluded("8,337", now, subscriptions)).isNull();
        // Arriva una piattaforma a cui non è abbonato
        assertThat(DailyChecksService.newlyIncluded("8", now, List.of("119"))).isNull();
    }

    @Test
    void ogniUmoreHaGeneriPerFilmESerie() {
        for (String mood : List.of("leggero", "risate", "romantico", "commovente", "horror", "tensione",
                "giallo", "cervellotico", "adrenalina", "fantastico", "famiglia", "storia", "documentario")) {
            assertThat(Moods.genres(mood, "movie")).isNotBlank();
            assertThat(Moods.genres(mood, "tv")).isNotBlank();
            assertThat(Moods.label(mood)).isNotBlank();
        }
        assertThat(Moods.genres("boh", "movie")).isNull();
    }

    @Test
    void sorprendimiNonProponeTitoliEsclusiOSenzaLocandina() {
        TmdbMovieDto seen = new TmdbMovieDto();
        seen.setId(1L);
        seen.setTitle("Già visto");
        seen.setPosterPath("/1.jpg");
        TmdbMovieDto noPoster = new TmdbMovieDto();
        noPoster.setId(2L);
        noPoster.setTitle("Senza locandina");
        TmdbMovieDto ok = new TmdbMovieDto();
        ok.setId(3L);
        ok.setTitle("Da vedere");
        ok.setPosterPath("/3.jpg");

        for (int i = 0; i < 20; i++) {
            assertThat(SurpriseService.pickFrom(List.of(seen, noPoster, ok), "movie",
                    java.util.Set.of("movie:1"), new java.util.Random(i)).getId()).isEqualTo("3");
        }
        assertThat(SurpriseService.pickFrom(List.of(seen), "movie", java.util.Set.of("movie:1"),
                new java.util.Random())).isNull();
    }

    @Test
    void iPeriodiDiventanoAnni() {
        assertThat(SurpriseService.eraYears("classici")).containsExactly(1900, 1989);
        assertThat(SurpriseService.eraYears("90-2000")).containsExactly(1990, 2009);
        assertThat(SurpriseService.eraYears(null)).isNull();
        assertThat(SurpriseService.eraYears("boh")).isNull();
    }
}
