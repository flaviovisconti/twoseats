package com.cinemapp.service;

import com.cinemapp.dto.user.ReportRequest;
import com.cinemapp.entity.Follow;
import com.cinemapp.entity.Report;
import com.cinemapp.entity.User;
import com.cinemapp.repository.BlockRepository;
import com.cinemapp.repository.FollowRepository;
import com.cinemapp.repository.ReportRepository;
import com.cinemapp.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class ModerationServiceTest {

    private final BlockRepository blocks = mock(BlockRepository.class);
    private final ReportRepository reports = mock(ReportRepository.class);
    private final FollowRepository follows = mock(FollowRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final ModerationService service = new ModerationService(blocks, reports, follows, users);

    private final UUID me = UUID.randomUUID();
    private final UUID other = UUID.randomUUID();

    @Test
    void bloccareTogliIFollowInEntrambeLeDirezioni() {
        when(users.findById(any())).thenAnswer(inv -> Optional.of(User.builder().id(inv.getArgument(0)).build()));
        Follow mine = Follow.builder().id(UUID.randomUUID()).build();
        Follow theirs = Follow.builder().id(UUID.randomUUID()).build();
        when(follows.findByFollowerIdAndFollowedId(me, other)).thenReturn(Optional.of(mine));
        when(follows.findByFollowerIdAndFollowedId(other, me)).thenReturn(Optional.of(theirs));

        service.block(me, other);

        verify(blocks).save(any());
        verify(follows).delete(mine);
        verify(follows).delete(theirs);
    }

    @Test
    void nonSiPuoBloccareSeStessi() {
        assertThatThrownBy(() -> service.block(me, me)).isInstanceOf(ResponseStatusException.class);
    }

    @Test
    void chiEBloccatoNonPuoInteragire() {
        when(blocks.findHiddenIds(me)).thenReturn(List.of(other));
        assertThatThrownBy(() -> service.requireNotBlocked(me, other)).isInstanceOf(ResponseStatusException.class);
    }

    @Test
    void laSegnalazioneSiSalvaUnaVoltaSola() {
        when(users.findById(me)).thenReturn(Optional.of(User.builder().id(me).build()));
        service.report(me, new ReportRequest("log", "abc", "spoiler", "  rovina il finale  "));

        ArgumentCaptor<Report> saved = ArgumentCaptor.forClass(Report.class);
        verify(reports).save(saved.capture());
        assertThat(saved.getValue().getTargetType()).isEqualTo(Report.TargetType.LOG);
        assertThat(saved.getValue().getReason()).isEqualTo(Report.Reason.SPOILER);
        assertThat(saved.getValue().getNote()).isEqualTo("rovina il finale");

        when(reports.existsByReporterIdAndTargetTypeAndTargetId(me, Report.TargetType.LOG, "xyz")).thenReturn(true);
        service.report(me, new ReportRequest("LOG", "xyz", "SPAM", null));
        verify(reports, never()).save(org.mockito.ArgumentMatchers.argThat(r -> "xyz".equals(r.getTargetId())));
    }

    @Test
    void tipoOMotivoSbagliatiVengonoRifiutati() {
        assertThatThrownBy(() -> service.report(me, new ReportRequest("FILM", "1", "SPAM", null)))
                .isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> service.report(me, new ReportRequest("LOG", "1", "BOH", null)))
                .isInstanceOf(ResponseStatusException.class);
    }
}
