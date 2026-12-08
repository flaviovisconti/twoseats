package com.cinemapp.service;

import com.cinemapp.dto.user.ReportItemDto;
import com.cinemapp.entity.Comment;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Report;
import com.cinemapp.entity.Review;
import com.cinemapp.entity.User;
import com.cinemapp.repository.CommentRepository;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.ReportRepository;
import com.cinemapp.repository.ReviewRepository;
import com.cinemapp.repository.UserRepository;
import org.junit.jupiter.api.Test;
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

class ReportReviewServiceTest {

    private final ReportRepository reports = mock(ReportRepository.class);
    private final MovieLogRepository logs = mock(MovieLogRepository.class);
    private final ReviewRepository reviews = mock(ReviewRepository.class);
    private final CommentRepository comments = mock(CommentRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final AvatarService avatars = mock(AvatarService.class);
    private final ReportReviewService service =
            new ReportReviewService(reports, logs, reviews, comments, users, avatars, "Flavio, anna");

    private final User moderator = User.builder().id(UUID.randomUUID()).username("flavio").build();
    private final User someone = User.builder().id(UUID.randomUUID()).username("mario").build();

    {
        when(users.findById(moderator.getId())).thenReturn(Optional.of(moderator));
        when(users.findById(someone.getId())).thenReturn(Optional.of(someone));
    }

    @Test
    void soloIModeratoriVedonoLeSegnalazioni() {
        assertThat(service.isModerator(moderator.getId())).isTrue();
        assertThat(service.isModerator(someone.getId())).isFalse();
        assertThatThrownBy(() -> service.open(someone.getId())).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> service.decide(someone.getId(), UUID.randomUUID(), "DISMISS"))
                .isInstanceOf(ResponseStatusException.class);
    }

    @Test
    void piuSegnalazioniDelloStessoCommentoDiventanoUnaRiga() {
        Comment comment = Comment.builder().id(UUID.randomUUID()).user(someone).text("finale: muoiono tutti")
                .log(MovieLog.builder().movieTitle("Titanic").build()).build();
        Report first = report(Report.TargetType.COMMENT, comment.getId().toString());
        Report second = report(Report.TargetType.COMMENT, comment.getId().toString());
        when(reports.findByStatusOrderByCreatedAtAsc("OPEN")).thenReturn(List.of(first, second));
        when(comments.findById(comment.getId())).thenReturn(Optional.of(comment));

        List<ReportItemDto> open = service.open(moderator.getId());

        assertThat(open).hasSize(1);
        assertThat(open.get(0).reports()).isEqualTo(2);
        assertThat(open.get(0).content()).isEqualTo("finale: muoiono tutti");
        assertThat(open.get(0).author()).isEqualTo("mario");
        assertThat(open.get(0).title()).isEqualTo("Titanic");
    }

    @Test
    void togliereUnaRecensioneLasciaIlFilmNelDiarioEChiudeLeSegnalazioni() {
        MovieLog movieLog = MovieLog.builder().id(UUID.randomUUID()).user(someone).build();
        Review review = Review.builder().id(UUID.randomUUID()).log(movieLog).text("spoiler").build();
        Report first = report(Report.TargetType.LOG, movieLog.getId().toString());
        Report second = report(Report.TargetType.LOG, movieLog.getId().toString());
        when(reports.findById(first.getId())).thenReturn(Optional.of(first));
        when(logs.findById(movieLog.getId())).thenReturn(Optional.of(movieLog));
        when(reviews.findByLog(movieLog)).thenReturn(Optional.of(review));
        when(reports.findByTargetTypeAndTargetIdAndStatus(Report.TargetType.LOG, movieLog.getId().toString(), "OPEN"))
                .thenReturn(List.of(first, second));

        service.decide(moderator.getId(), first.getId(), "remove");

        verify(reviews).delete(review);
        verify(logs, never()).delete(any());
        assertThat(first.getStatus()).isEqualTo("REMOVED");
        assertThat(second.getStatus()).isEqualTo("REMOVED");
    }

    @Test
    void archiviareNonCancellaNiente() {
        Report r = report(Report.TargetType.COMMENT, UUID.randomUUID().toString());
        when(reports.findById(r.getId())).thenReturn(Optional.of(r));
        when(reports.findByTargetTypeAndTargetIdAndStatus(any(), any(), any())).thenReturn(List.of(r));

        service.decide(moderator.getId(), r.getId(), "DISMISS");

        verify(comments, never()).delete(any());
        assertThat(r.getStatus()).isEqualTo("DISMISSED");
    }

    @Test
    void perUnUtenteSegnalatoTogliereVuolDireTogliereLaFotoProfilo() {
        Report r = report(Report.TargetType.USER, someone.getId().toString());
        when(reports.findById(r.getId())).thenReturn(Optional.of(r));
        when(reports.findByTargetTypeAndTargetIdAndStatus(any(), any(), any())).thenReturn(List.of(r));

        service.decide(moderator.getId(), r.getId(), "REMOVE");

        verify(avatars).remove(someone.getId());
        assertThat(r.getStatus()).isEqualTo("REMOVED");
    }

    private Report report(Report.TargetType type, String targetId) {
        return Report.builder().id(UUID.randomUUID()).targetType(type).targetId(targetId)
                .reason(Report.Reason.SPOILER).status("OPEN").reporter(moderator).build();
    }
}
