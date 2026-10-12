package com.cinemapp.config;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

// Hibernate (ddl-auto=update) aggiunge tabelle e colonne ma non cambia quelle esistenti.
// Qui le poche modifiche che servono al database già creato; ripeterle non fa danni
@Slf4j
@Component
@RequiredArgsConstructor
public class SchemaFixes implements ApplicationRunner {

    private final JdbcTemplate jdbc;

    @Override
    public void run(ApplicationArguments args) {
        // Gli avvisi di TwoSeats non hanno un autore
        execute("ALTER TABLE notifications ALTER COLUMN actor_id DROP NOT NULL");
        // Il vincolo creato con i primi tipi di notifica rifiuterebbe quelli nuovi
        execute("ALTER TABLE notifications DROP CONSTRAINT IF EXISTS notifications_type_check");
    }

    private void execute(String sql) {
        try {
            jdbc.execute(sql);
        } catch (Exception e) {
            log.warn("Modifica allo schema non applicata ({}): {}", sql, e.getMessage());
        }
    }
}
