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

import static org.springframework.web.util.HtmlUtils.htmlEscape;

// Invio delle email con il server SMTP di spring.mail.* (in secrets.properties).
// Senza configurazione (es. sul Mac) le email non partono: il link finisce nel log del server
@Slf4j
@Service
public class MailService {

    // Colori dell'app (AppColors)
    private static final String BACKGROUND = "#141210";
    private static final String SURFACE = "#1C1916";
    private static final String SURFACE_HIGH = "#25211D";
    private static final String LINE = "#3A342E";
    private static final String TEXT_PRIMARY = "#F2EDE6";
    private static final String TEXT_BODY = "#E0D9CF";
    private static final String TEXT_MUTED = "#B0A79C";
    private static final String TEXT_FAINT = "#8C8379";
    private static final String ACCENT = "#F2A93B";
    private static final String ON_ACCENT = "#1F1608";
    private static final String FONT = "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif";

    private final ObjectProvider<JavaMailSender> sender;
    private final String from;
    private final String publicUrl;

    public MailService(ObjectProvider<JavaMailSender> sender,
                       @Value("${cinemapp.mail.from:TwoSeats <noreply@twoseatsapp.com>}") String from,
                       @Value("${cinemapp.public-url:https://twoseatsapp.com}") String publicUrl) {
        this.sender = sender;
        this.from = from;
        this.publicUrl = publicUrl.replaceAll("/+$", "");
    }

    public void send(String to, MailMessage message) {
        JavaMailSender mail = sender.getIfAvailable();
        if (mail == null) {
            log.warn("Email non configurata: a {} andrebbe \"{}\" con il link {}", to, message.subject(), message.link());
            return;
        }
        try {
            MimeMessage mime = mail.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(mime, true, "UTF-8");
            helper.setFrom(from);
            helper.setTo(to);
            helper.setSubject(message.subject());
            helper.setText(plain(message), html(message));
            mail.send(mime);
        } catch (MessagingException | MailException e) {
            log.error("Email a {} non inviata: {}", to, e.getMessage());
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Non riusciamo a mandare l'email. Riprova tra qualche minuto.", e);
        }
    }

    // Versione solo testo, per i programmi di posta che non mostrano l'HTML
    String plain(MailMessage m) {
        StringBuilder text = new StringBuilder()
                .append(m.title()).append("\n\n")
                .append(m.text()).append("\n\n")
                .append(m.button()).append(": ").append(m.link()).append("\n\n");
        for (MailMessage.Highlight h : m.highlights()) {
            text.append(h.icon()).append(" ").append(h.title()).append(" – ").append(h.text()).append("\n");
        }
        if (!m.highlights().isEmpty()) text.append("\n");
        return text.append(m.note()).append("\n\n— TwoSeats\n").append(publicUrl).toString();
    }

    // Impaginazione a tabelle con stili in linea: è quella che i programmi di posta mostrano meglio
    String html(MailMessage m) {
        String link = htmlEscape(m.link());
        StringBuilder highlights = new StringBuilder();
        for (MailMessage.Highlight h : m.highlights()) {
            highlights.append("""
                    <tr><td style="padding:0 0 12px">
                      <table role="presentation" width="100%%" cellpadding="0" cellspacing="0" style="background:%s;border-radius:14px">
                        <tr>
                          <td width="52" style="padding:14px 0 14px 16px;font-size:24px;line-height:1;vertical-align:top">%s</td>
                          <td style="padding:14px 16px 14px 4px;font-family:%s">
                            <div style="color:%s;font-size:15px;font-weight:700;margin:0 0 2px">%s</div>
                            <div style="color:%s;font-size:14px;line-height:1.45">%s</div>
                          </td>
                        </tr>
                      </table>
                    </td></tr>
                    """.formatted(SURFACE_HIGH, h.icon(), FONT, TEXT_PRIMARY, htmlEscape(h.title()),
                    TEXT_MUTED, htmlEscape(h.text())));
        }
        return """
                <!doctype html>
                <html lang="it">
                <head>
                  <meta charset="utf-8">
                  <meta name="viewport" content="width=device-width,initial-scale=1">
                  <meta name="color-scheme" content="dark">
                  <meta name="supported-color-schemes" content="dark">
                  <title>%s</title>
                </head>
                <body style="margin:0;padding:0;background:%s">
                  <div style="display:none;max-height:0;overflow:hidden;opacity:0">%s</div>
                  <table role="presentation" width="100%%" cellpadding="0" cellspacing="0" style="background:%s">
                    <tr><td align="center" style="padding:32px 16px">
                      <table role="presentation" width="100%%" cellpadding="0" cellspacing="0" style="max-width:520px">
                        <tr><td style="padding:0 4px 20px">
                          <table role="presentation" cellpadding="0" cellspacing="0"><tr>
                            <td style="padding-right:12px"><img src="%s/icons/Icon-192.png" width="44" height="44" alt="" style="display:block;border:0;border-radius:12px"></td>
                            <td style="font-family:%s;font-size:22px;font-weight:800;color:%s;letter-spacing:-0.3px">TwoSeats</td>
                          </tr></table>
                        </td></tr>
                        <tr><td style="background:%s;border:1px solid %s;border-radius:20px;overflow:hidden">
                          <div style="height:4px;background:%s;font-size:0;line-height:0">&nbsp;</div>
                          <table role="presentation" width="100%%" cellpadding="0" cellspacing="0">
                            <tr><td style="padding:32px 28px 8px;font-family:%s">
                              <h1 style="margin:0 0 14px;color:%s;font-size:26px;line-height:1.25;font-weight:800">%s</h1>
                              <p style="margin:0 0 28px;color:%s;font-size:16px;line-height:1.6">%s</p>
                              <table role="presentation" cellpadding="0" cellspacing="0" style="margin:0 0 28px"><tr>
                                <td style="background:%s;border-radius:999px">
                                  <a href="%s" style="display:inline-block;padding:15px 28px;font-family:%s;font-size:16px;font-weight:800;color:%s;text-decoration:none;border-radius:999px">%s</a>
                                </td>
                              </tr></table>
                            </td></tr>
                            <tr><td style="padding:0 28px">
                              <table role="presentation" width="100%%" cellpadding="0" cellspacing="0">%s</table>
                            </td></tr>
                            <tr><td style="padding:8px 28px 28px;font-family:%s">
                              <p style="margin:0 0 16px;color:%s;font-size:14px;line-height:1.55">%s</p>
                              <p style="margin:0;color:%s;font-size:12px;line-height:1.5">Il pulsante non funziona? Copia questo indirizzo nel browser:<br><a href="%s" style="color:%s;word-break:break-all">%s</a></p>
                            </td></tr>
                          </table>
                        </td></tr>
                        <tr><td style="padding:22px 8px 0;font-family:%s;text-align:center;color:%s;font-size:12px;line-height:1.6">
                          🍿 TwoSeats · il diario dei tuoi film e le serate da scegliere insieme<br>
                          <a href="%s" style="color:%s;text-decoration:none">twoseatsapp.com</a> · <a href="%s/privacy.html" style="color:%s;text-decoration:none">Privacy</a><br>
                          Questa è un'email di servizio: ti scriviamo solo per il tuo account.
                        </td></tr>
                      </table>
                    </td></tr>
                  </table>
                </body>
                </html>
                """.formatted(
                htmlEscape(m.subject()), BACKGROUND, htmlEscape(m.preheader()), BACKGROUND,
                publicUrl, FONT, ACCENT,
                SURFACE, LINE, ACCENT,
                FONT, TEXT_PRIMARY, htmlEscape(m.title()), TEXT_BODY, htmlEscape(m.text()),
                ACCENT, link, FONT, ON_ACCENT, htmlEscape(m.button()),
                highlights,
                FONT, TEXT_MUTED, htmlEscape(m.note()), TEXT_FAINT, link, ACCENT, link,
                FONT, TEXT_FAINT, publicUrl, ACCENT, publicUrl, ACCENT);
    }
}
