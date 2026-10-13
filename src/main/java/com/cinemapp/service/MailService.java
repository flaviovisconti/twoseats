package com.cinemapp.service;

import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.mail.MailException;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.util.HtmlUtils;

// Invio delle email con il server SMTP di spring.mail.* (in secrets.properties).
// Senza configurazione (es. sul Mac) le email non partono: il link finisce nel log del server
@Slf4j
@Service
public class MailService {

    private final ObjectProvider<JavaMailSender> sender;
    private final String from;

    public MailService(ObjectProvider<JavaMailSender> sender,
                       @Value("${cinemapp.mail.from:TwoSeats <noreply@twoseatsapp.com>}") String from) {
        this.sender = sender;
        this.from = from;
    }

    // Email con un solo pulsante: titolo, testo, pulsante con il link e una nota finale
    public void sendLink(String to, String subject, String title, String text, String button, String link, String footer) {
        JavaMailSender mail = sender.getIfAvailable();
        if (mail == null) {
            log.warn("Email non configurata: a {} andrebbe \"{}\" con il link {}", to, subject, link);
            return;
        }
        try {
            MimeMessage message = mail.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(message, true, "UTF-8");
            helper.setFrom(from);
            helper.setTo(to);
            helper.setSubject(subject);
            helper.setText(plain(title, text, link, footer), html(title, text, button, link, footer));
            mail.send(message);
        } catch (MessagingException | MailException e) {
            log.error("Email a {} non inviata: {}", to, e.getMessage());
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Non riusciamo a mandare l'email. Riprova tra qualche minuto.", e);
        }
    }

    private static String plain(String title, String text, String link, String footer) {
        return title + "\n\n" + text + "\n\n" + link + "\n\n" + footer + "\n\nTwoSeats";
    }

    private static String html(String title, String text, String button, String link, String footer) {
        String l = HtmlUtils.htmlEscape(link);
        return """
                <div style="background:#141210;padding:32px 16px;font-family:-apple-system,Segoe UI,Roboto,sans-serif">
                  <div style="max-width:480px;margin:0 auto;background:#1C1916;border-radius:16px;padding:28px;color:#E0D9CF">
                    <div style="color:#F2A93B;font-weight:800;font-size:20px;margin-bottom:20px">TwoSeats</div>
                    <h1 style="color:#F2EDE6;font-size:22px;margin:0 0 12px">%s</h1>
                    <p style="font-size:16px;line-height:1.5;margin:0 0 24px">%s</p>
                    <a href="%s" style="display:inline-block;background:#F2A93B;color:#1F1608;text-decoration:none;font-weight:700;padding:12px 20px;border-radius:10px">%s</a>
                    <p style="font-size:13px;line-height:1.5;color:#8C8379;margin:24px 0 0">%s<br><br>Se il pulsante non funziona, copia questo indirizzo nel browser:<br><span style="word-break:break-all">%s</span></p>
                  </div>
                </div>
                """.formatted(HtmlUtils.htmlEscape(title), HtmlUtils.htmlEscape(text), l,
                HtmlUtils.htmlEscape(button), HtmlUtils.htmlEscape(footer), l);
    }
}
