package com.cinemapp.service;

import com.cinemapp.dto.match.LikeCount;
import com.cinemapp.dto.match.MatchStatusResponse;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MatchSessionRepository;
import com.cinemapp.repository.MatchSwipeRepository;
import com.cinemapp.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class MatchServiceTest {

    private final MatchSwipeRepository swipes = mock(MatchSwipeRepository.class);
    private final MatchService service = new MatchService(mock(MatchSessionRepository.class), swipes,
            mock(UserRepository.class), mock(MatchRoundService.class), mock(TmdbService.class),
            mock(SocialService.class), mock(SimpMessagingTemplate.class));

    private MatchSession roomOfThreeAllFinished() {
        User host = User.builder().id(UUID.randomUUID()).username("anna").build();
        MatchSession session = MatchSession.builder().id(UUID.randomUUID()).host(host).currentRound(1).build();
        session.addMember(host);
        session.addMember(User.builder().id(UUID.randomUUID()).username("bruno").build());
        session.addMember(User.builder().id(UUID.randomUUID()).username("carla").build());
        session.getMembers().forEach(m -> m.setFinishedRound(1));
        return session;
    }

    @Test
    void iRisultatiDistinguonoTuttiEMaggioranza() {
        when(swipes.countLikes(any(), any(), anyInt())).thenReturn(List.of(
                new LikeCount("10", 3L), new LikeCount("20", 2L), new LikeCount("30", 1L)));

        MatchStatusResponse status = service.buildStatus(roomOfThreeAllFinished());

        assertThat(status.getComplete()).isTrue();
        assertThat(status.getMatchedTmdbIds()).containsExactly("10");
        assertThat(status.getMajorityTmdbIds()).containsExactly("20");
        assertThat(status.getLikeCounts()).containsEntry("30", 1L);
    }

    @Test
    void primaDellaFineNonSiVedonoIRisultati() {
        MatchSession session = roomOfThreeAllFinished();
        session.getMembers().get(2).setFinishedRound(null);

        MatchStatusResponse status = service.buildStatus(session);

        assertThat(status.getComplete()).isFalse();
        assertThat(status.getFinishedCount()).isEqualTo(2);
        assertThat(status.getMatchedTmdbIds()).isEmpty();
    }

    @Test
    void laDurataSiLeggeInOreEMinuti() {
        assertThat(MatchService.formatMinutes(45)).isEqualTo("45 min");
        assertThat(MatchService.formatMinutes(120)).isEqualTo("2 h");
        assertThat(MatchService.formatMinutes(100)).isEqualTo("1 h 40 min");
    }
}
