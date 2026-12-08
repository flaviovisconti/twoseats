package com.cinemapp.service;

import java.util.List;

// Contenuto di un'email di servizio, impaginata da MailService con i colori dell'app.
// preheader = la riga di anteprima che i programmi di posta mostrano accanto all'oggetto;
// highlights = righe facoltative con un'icona (emoji) e un testo, sotto il pulsante
public record MailMessage(
        String subject,
        String preheader,
        String title,
        String text,
        String button,
        String link,
        List<Highlight> highlights,
        String note) {

    public record Highlight(String icon, String title, String text) {
    }
}
