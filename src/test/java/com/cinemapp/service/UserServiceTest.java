package com.cinemapp.service;

import com.cinemapp.dto.auth.LoginRequest;
import com.cinemapp.dto.auth.RegisterRequest;
import com.cinemapp.entity.User;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.security.JwtService;
import com.cinemapp.security.PasswordHasher;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class UserServiceTest {

    private final UserRepository users = mock(UserRepository.class);
    private final PasswordHasher hasher = new PasswordHasher();
    private final UserService service =
            new UserService(users, hasher, new JwtService("una-chiave-di-prova-lunga-almeno-32-caratteri"),
                    new com.cinemapp.security.LoginAttempts(), org.mockito.Mockito.mock(com.cinemapp.security.TokenVersions.class));

    private User user(String password) {
        return User.builder().id(UUID.randomUUID()).username("anna").email("anna@mail.it").password(password).build();
    }

    @Test
    void passwordSbagliataDa401() {
        when(users.findByEmailIgnoreCase("anna@mail.it")).thenReturn(Optional.of(user(hasher.hash("giusta123"))));

        assertThatThrownBy(() -> service.loginUser(new LoginRequest("anna@mail.it", "sbagliata")))
                .isInstanceOf(ResponseStatusException.class)
                .extracting(e -> ((ResponseStatusException) e).getStatusCode())
                .isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void emailInesistenteDaLoStesso401() {
        when(users.findByEmailIgnoreCase(any())).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.loginUser(new LoginRequest("nessuno@mail.it", "x")))
                .extracting(e -> ((ResponseStatusException) e).getStatusCode())
                .isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void ilLoginDiUnAccountVecchioConverteLaPasswordInHash() {
        User legacy = user("vecchia123");
        when(users.findByEmailIgnoreCase("anna@mail.it")).thenReturn(Optional.of(legacy));

        var response = service.loginUser(new LoginRequest("anna@mail.it", "vecchia123"));

        assertThat(response.getToken()).isNotBlank();
        assertThat(legacy.getPassword()).startsWith("$2");
        verify(users).save(legacy);
    }

    @Test
    void laRegistrazioneSalvaSoloLHash() {
        when(users.save(any())).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });

        var response = service.registerUser(new RegisterRequest("giulia", "Giulia@Mail.it", "password123"));

        assertThat(response.getEmail()).isEqualTo("giulia@mail.it");
        verify(users).save(org.mockito.ArgumentMatchers.argThat(u -> u.getPassword().startsWith("$2")));
    }

    @Test
    void dopoLaRegistrazioneNonSiEntraFinchéLEmailNonÈConfermata() {
        when(users.save(any())).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });

        var response = service.registerUser(new RegisterRequest("giulia", "giulia@mail.it", "password123"));

        assertThat(response.getToken()).isNull();
        assertThat(response.getEmailVerified()).isFalse();
        verify(users).save(org.mockito.ArgumentMatchers.argThat(u -> Boolean.FALSE.equals(u.getEmailVerified())));
    }

    @Test
    void emailNonConfermataDa403ConPasswordGiusta() {
        User pending = user(hasher.hash("giusta123"));
        pending.setEmailVerified(false);
        when(users.findByEmailIgnoreCase("anna@mail.it")).thenReturn(Optional.of(pending));

        assertThatThrownBy(() -> service.loginUser(new LoginRequest("anna@mail.it", "giusta123")))
                .extracting(e -> ((ResponseStatusException) e).getStatusCode())
                .isEqualTo(HttpStatus.FORBIDDEN);
        // Con la password sbagliata resta il solito 401: non si scopre che l'account esiste
        assertThatThrownBy(() -> service.loginUser(new LoginRequest("anna@mail.it", "sbagliata")))
                .extracting(e -> ((ResponseStatusException) e).getStatusCode())
                .isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void gliAccountCreatiPrimaDellaVerificaEntranoComeSempre() {
        when(users.findByEmailIgnoreCase("anna@mail.it")).thenReturn(Optional.of(user(hasher.hash("giusta123"))));

        assertThat(service.loginUser(new LoginRequest("anna@mail.it", "giusta123")).getToken()).isNotBlank();
    }

    @Test
    void emailGiaUsataDa409() {
        when(users.existsByEmailIgnoreCase("anna@mail.it")).thenReturn(true);

        assertThatThrownBy(() -> service.registerUser(new RegisterRequest("anna2", "anna@mail.it", "password123")))
                .extracting(e -> ((ResponseStatusException) e).getStatusCode())
                .isEqualTo(HttpStatus.CONFLICT);
        verify(users, never()).save(any());
    }

    @Test
    void passwordTroppoCortaDa400() {
        assertThatThrownBy(() -> service.registerUser(new RegisterRequest("giulia", "g@mail.it", "corta")))
                .extracting(e -> ((ResponseStatusException) e).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
    }
}
