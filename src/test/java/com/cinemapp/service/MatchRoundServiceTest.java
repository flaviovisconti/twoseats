package com.cinemapp.service;

import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.User;
import com.cinemapp.entity.WatchlistItem;
import com.cinemapp.repository.WatchlistItemRepository;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class MatchRoundServiceTest {

    private final TmdbService tmdb = mock(TmdbService.class);
    private final WatchlistItemRepository watchlists = mock(WatchlistItemRepository.class);
    private final MatchRoundService service = new MatchRoundService(tmdb, watchlists);

    private final User anna = User.builder().id(UUID.randomUUID()).username("anna").build();
    private final User bruno = User.builder().id(UUID.randomUUID()).username("bruno").build();

    private WatchlistItem item(String id) {
        return WatchlistItem.builder().tmdbId(id).mediaType("movie").title("Film " + id).posterPath("/" + id).build();
    }

    private TmdbMovieDto tmdb(String id) {
        TmdbMovieDto dto = new TmdbMovieDto();
        dto.setId(Long.valueOf(id));
        dto.setTitle("Film " + id);
        dto.setPosterPath("/" + id);
        return dto;
    }

    private MatchSession session(String source) {
        return MatchSession.builder()
                .id(UUID.randomUUID())
                .user1(anna)
                .user2(bruno)
                .source(source)
                .mediaType("movie")
                .currentRound(1)
                .build();
    }

    @Test
    void dalleListeVengonoPrimaITitoliInComune() {
        when(watchlists.findByUserIdOrderByAddedAtDesc(anna.getId())).thenReturn(List.of(item("1"), item("2"), item("3")));
        when(watchlists.findByUserIdOrderByAddedAtDesc(bruno.getId())).thenReturn(List.of(item("3"), item("4"), item("1")));
        when(tmdb.findMediaSafely(eq("movie"), anyString())).thenAnswer(inv -> tmdb(inv.getArgument(1)));
        when(tmdb.getRecommendations(any(), any())).thenReturn(List.of());

        List<String> ids = service.getOrCreateRound(session("watchlists")).stream().map(MediaDto::getId).toList();

        assertThat(ids).hasSize(4);
        assertThat(ids.subList(0, 2)).containsExactlyInAnyOrder("1", "3"); // in tutte e due le liste
        assertThat(ids.subList(2, 4)).containsExactlyInAnyOrder("2", "4");
    }

    @Test
    void ilRoundVieneSalvatoEPoiRiletto() {
        when(tmdb.discover(eq("movie"), any(), any(), any(Integer.class)))
                .thenReturn(List.of(tmdb("10"), tmdb("11"), tmdb("12")));
        MatchSession session = session("popular");

        List<MediaDto> first = service.getOrCreateRound(session);
        List<MediaDto> again = service.getOrCreateRound(session);

        assertThat(again).usingRecursiveComparison().isEqualTo(first);
        assertThat(session.getUsedKeys()).contains("movie:10", "movie:11", "movie:12");
        // La seconda volta la lista arriva dalla stanza, senza richiamare TMDB
        verify(tmdb, times(5)).discover(eq("movie"), any(), any(), any(Integer.class));
    }

    @Test
    void ilNuovoRoundNonRipeteITitoliGiaProposti() {
        when(tmdb.discover(eq("movie"), any(), any(), any(Integer.class)))
                .thenReturn(List.of(tmdb("10"), tmdb("11"), tmdb("12")));
        MatchSession session = session("popular");
        session.setUsedKeys("movie:10,movie:11");

        List<String> ids = service.getOrCreateRound(session).stream().map(MediaDto::getId).toList();

        assertThat(ids).containsExactly("12");
    }

    @Test
    void conLeListeServeCheEntrambiSianoEntrati() {
        MatchSession session = session("watchlists");
        session.setUser2(null);

        assertThatThrownBy(() -> service.getOrCreateRound(session)).isInstanceOf(ResponseStatusException.class);
    }
}
