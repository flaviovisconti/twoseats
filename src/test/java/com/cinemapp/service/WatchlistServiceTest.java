package com.cinemapp.service;

import com.cinemapp.dto.watchlist.WatchlistRequest;
import com.cinemapp.entity.WatchlistItem;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import org.junit.jupiter.api.Test;

import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

class WatchlistServiceTest {

    private final WatchlistItemRepository repo = mock(WatchlistItemRepository.class);
    private final TmdbService tmdb = mock(TmdbService.class);
    private final WatchlistService service = new WatchlistService(repo, mock(UserRepository.class), tmdb);

    @Test
    void aggiungereDueVolteNonCreaDoppioni() {
        UUID userId = UUID.randomUUID();
        WatchlistItem existing = WatchlistItem.builder().tmdbId("438631").mediaType("movie").title("Dune").build();
        when(repo.findByUserIdAndTmdbIdAndMediaType(userId, "438631", "movie")).thenReturn(Optional.of(existing));

        var result = service.add(new WatchlistRequest(userId, "438631", "movie"));

        assertThat(result.getTitle()).isEqualTo("Dune");
        verify(repo, never()).save(any());
        verifyNoInteractions(tmdb);
    }

    @Test
    void unTipoSconosciutoValeComeFilm() {
        UUID userId = UUID.randomUUID();
        when(repo.existsByUserIdAndTmdbIdAndMediaType(userId, "1", "movie")).thenReturn(true);

        assertThat(service.contains(userId, "qualcosa", "1")).isTrue();
        verify(repo, never()).existsByUserIdAndTmdbIdAndMediaType(any(), anyString(), org.mockito.ArgumentMatchers.eq("qualcosa"));
    }
}
