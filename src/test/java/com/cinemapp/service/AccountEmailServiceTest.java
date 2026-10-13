package com.cinemapp.service;

import com.cinemapp.entity.EmailToken;
import com.cinemapp.entity.User;
import com.cinemapp.repository.EmailTokenRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.security.PasswordHasher;
import com.cinemapp.security.TokenVersions;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class AccountEmailServiceTest {

    private final EmailTokenRepository tokens = mock(EmailTokenRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final PasswordHasher hasher = new PasswordHasher();
    private final TokenVersions versions = mock(TokenVersions.class);
    private final MailService mail = mock(MailService.class);
    private final AccountEmailService service =
            new AccountEmailService(tokens, users, hasher, versions, mail, "https://twoseatsapp.com/");

    private final List<EmailToken> saved = new ArrayList<>();
    private final User anna = User.builder().id(UUID.randomUUID()).username("anna").email("anna@mail.it")
            .password(hasher.hash("vecchia123")).emailVerified(false).build();

    {
        when(tokens.save(any())).thenAnswer(inv -> {
            EmailToken t = inv.getArgument(0);
            t.setCreatedAt(LocalDateTime.now());
            saved.add(t);
            return t;
        });
        when(tokens.findByTokenHash(anyString())).thenAnswer(inv -> saved.stream()
                .filter(t -> t.getTokenHash().equals(inv.getArgument(0))).findFirst());
        when(users.findById(anna.getId())).thenReturn(Optional.of(anna));
        when(users.findByEmailIgnoreCase("anna@mail.it")).thenReturn(Optional.of(anna));
    }

    // Il link mandato per email (ultimo parametro "link" di sendLink)
    private String sentLink() {
        ArgumentCaptor<String> link = ArgumentCaptor.forClass(String.class);
        verify(mail).sendLink(eq("anna@mail.it"), anyString(), anyString(), anyString(), anyString(), link.capture(), anyString());
        return link.getValue();
    }

    @Test
    void ilLinkDiConfermaConfermaLAccountUnaVoltaSola() {
        service.sendVerification(anna.getId());
        String link = sentLink();
        assertThat(link).startsWith("https://twoseatsapp.com/api/auth/verify-email?token=");
        String token = link.substring(link.indexOf("token=") + 6);

        // Nel database c'è solo l'impronta, non il codice
        assertThat(saved.get(0).getTokenHash()).isNotEqualTo(token).hasSize(64);

        assertThat(service.verify(token)).isEqualTo(AccountEmailService.VerifyResult.OK);
        assertThat(anna.getEmailVerified()).isTrue();
        verify(tokens).useAll(eq(anna.getId()), eq(EmailToken.Purpose.VERIFY), any());

        // Riaperto dopo la conferma: va ancora bene, l'account è confermato
        saved.get(0).setUsedAt(LocalDateTime.now());
        assertThat(service.verify(token)).isEqualTo(AccountEmailService.VerifyResult.OK);
        assertThat(service.verify("inventato")).isEqualTo(AccountEmailService.VerifyResult.INVALID);

        // Un link già usato non conferma un account che nel frattempo non risulta confermato
        anna.setEmailVerified(false);
        assertThat(service.verify(token)).isEqualTo(AccountEmailService.VerifyResult.INVALID);
    }

    @Test
    void ilRecuperoCambiaLaPasswordEFaUscireTuttiIDispositivi() {
        service.requestReset("anna@mail.it");
        String link = sentLink();
        assertThat(link).startsWith("https://twoseatsapp.com/?reset=");
        String token = link.substring(link.indexOf("reset=") + 6);

        service.resetPassword(token, "nuovapassword");

        assertThat(hasher.matches("nuovapassword", anna.getPassword())).isTrue();
        assertThat(anna.getEmailVerified()).isTrue();
        verify(versions).bump(anna.getId());
    }

    @Test
    void unLinkScadutoNonCambiaLaPassword() {
        service.requestReset("anna@mail.it");
        String link = sentLink();
        saved.get(0).setExpiresAt(LocalDateTime.now().minusMinutes(1));

        assertThatThrownBy(() -> service.resetPassword(link.substring(link.indexOf("reset=") + 6), "nuovapassword"))
                .isInstanceOf(ResponseStatusException.class);
        assertThat(hasher.matches("vecchia123", anna.getPassword())).isTrue();
    }

    @Test
    void ilCodiceDiConfermaNonVaBeneComeCodiceDiRecupero() {
        service.sendVerification(anna.getId());
        String link = sentLink();

        assertThatThrownBy(() -> service.resetPassword(link.substring(link.indexOf("token=") + 6), "nuovapassword"))
                .isInstanceOf(ResponseStatusException.class);
    }

    @Test
    void perUnEmailSconosciutaNonPartNienteENonDaErrore() {
        when(users.findByEmailIgnoreCase("nessuno@mail.it")).thenReturn(Optional.empty());

        service.requestReset("nessuno@mail.it");
        service.resendVerification("nessuno@mail.it");

        verify(mail, never()).sendLink(any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void troppeRichiesteInUnOraVengonoIgnorate() {
        when(tokens.countByUserIdAndPurposeAndCreatedAtAfter(eq(anna.getId()), eq(EmailToken.Purpose.RESET), any()))
                .thenReturn((long) AccountEmailService.MAX_PER_HOUR);

        service.requestReset("anna@mail.it");

        verify(mail, never()).sendLink(any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void unAccountGiaConfermatoNonRiceveDiNuovoLaConferma() {
        anna.setEmailVerified(true);

        service.resendVerification("anna@mail.it");

        verify(mail, never()).sendLink(any(), any(), any(), any(), any(), any(), any());
    }
}
