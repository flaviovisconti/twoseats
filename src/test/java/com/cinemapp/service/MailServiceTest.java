package com.cinemapp.service;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.mail.javamail.JavaMailSender;

import java.nio.file.Files;
import java.nio.file.Path;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;

class MailServiceTest {

    @SuppressWarnings("unchecked")
    private final MailService service = new MailService(mock(ObjectProvider.class),
            "TwoSeats <noreply@twoseatsapp.com>", "https://twoseatsapp.com");

    @Test
    void lEmailDiConfermaHaIlPulsanteIlLogoEITestiProtetti() throws Exception {
        MailMessage message = AccountEmailService.verificationMessage("anna<b>", "https://twoseatsapp.com/api/auth/verify-email?token=abc");

        String html = service.html(message);
        String plain = service.plain(message);

        assertThat(html).contains("href=\"https://twoseatsapp.com/api/auth/verify-email?token=abc\"")
                .contains("https://twoseatsapp.com/icons/Icon-192.png")
                .contains("#F2A93B")
                .contains("Il Match")
                // Lo username è scritto dall'utente: niente HTML dentro l'email
                .contains("anna&lt;b&gt;").doesNotContain("anna<b>");
        assertThat(plain).contains("https://twoseatsapp.com/api/auth/verify-email?token=abc");

        // Anteprime da aprire nel browser: target/email-*.html
        Files.writeString(Path.of("target/email-conferma.html"),
                service.html(AccountEmailService.verificationMessage("anna", "https://twoseatsapp.com/api/auth/verify-email?token=abc")));
        Files.writeString(Path.of("target/email-password.html"),
                service.html(AccountEmailService.resetMessage("anna", "https://twoseatsapp.com/?reset=abc")));
    }
}
