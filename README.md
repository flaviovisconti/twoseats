# TwoSeats – Il diario del cinema da vivere in due

**🌐 Online su [twoseatsapp.com](https://twoseatsapp.com)**

TwoSeats è un'app per tenere il diario dei film e delle serie viste e per scegliere cosa guardare insieme. La funzione principale è **Match**: due o più persone entrano nella stessa stanza, scorrono le proposte e l'app trova in tempo reale i titoli che piacciono a tutti.

> **Nota sullo sviluppo:** progetto realizzato con il supporto di strumenti di AI generativa (es. Claude) per la scrittura del codice. Idea, requisiti, scelte tecniche, pubblicazione online e test sono stati curati da me. Il nome interno del progetto era *Cinemapp*.

## Funzionalità

- **Match**: stanza con codice o link d'invito, swipe in tempo reale (WebSocket), filtri per genere e piattaforma, più round fino al titolo scelto
- **Diario**: film visti con data, voto e rewatch, recensioni con avviso spoiler, avanzamento delle serie per episodio
- **"Cosa guardo stasera?" e "Sorprendimi"**: proposte filtrate per umore, tempo a disposizione, voto e abbonamenti, escludendo i titoli già visti
- **Dove vederlo**: piattaforme di streaming disponibili in Italia, con quelle dell'utente in cima
- **Social**: profili, persone seguite, feed degli amici con like e commenti, notifiche, compatibilità dei gusti tra due utenti, riepilogo dell'anno
- **Account**: registrazione con conferma via email, recupero della password, foto profilo
- **Sicurezza e moderazione**: password con BCrypt, accesso con token JWT, limite ai tentativi di accesso, segnalazioni e blocco degli utenti

## Architettura

| Parte | Tecnologie |
|---|---|
| Backend (`backend/`) | Java 17, Spring Boot, API REST, WebSocket (STOMP), JPA/Hibernate, pattern MVC, test con JUnit |
| Database | PostgreSQL (Neon) |
| App (`mobile/`) | Flutter (Dart), Provider; la stessa base di codice produce web, Android e iOS |
| Dati sui titoli | API di TMDB |
| Pubblicazione | server Ubuntu su Oracle Cloud, servizio systemd, tunnel Cloudflare per HTTPS, email con Resend |

Il backend serve anche la versione web dell'app, quindi API e pagina sono sullo stesso indirizzo. Gli script in `backend/deploy/` preparano il server e pubblicano gli aggiornamenti.

## Avvio in locale

**Backend**
1. Copia `backend/secrets.example.properties` in `backend/secrets.properties` e inserisci i tuoi dati: database PostgreSQL, chiave TMDB e chiave per i token
2. Da `backend/` avvia `./mvnw spring-boot:run` (porta 8080)

**App**
1. Da `mobile/` esegui `flutter pub get`
2. Avvia con `flutter run --dart-define=API_HOST=localhost:8080`

Le credenziali stanno solo in `secrets.properties`, che è escluso da Git.

## Cosa ho imparato

Progettazione di API REST e di un database relazionale, comunicazione in tempo reale con WebSocket, autenticazione con token e gestione sicura delle password, integrazione di un'API esterna, sviluppo di un'app multipiattaforma, test automatici e messa online di un servizio su un server Linux.
