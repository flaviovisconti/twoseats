package com.cinemapp.service;

import com.cinemapp.dto.auth.AuthResponse;
import com.cinemapp.dto.auth.LoginRequest;
import com.cinemapp.dto.auth.RegisterRequest;
import com.cinemapp.entity.User;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.security.JwtService;
import com.cinemapp.security.LoginAttempts;
import com.cinemapp.security.TokenVersions;
import java.util.UUID;
import com.cinemapp.security.PasswordHasher;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class UserService {
    private final UserRepository userRepository;
    private final PasswordHasher passwordHasher;
    private final JwtService jwtService;
    private final LoginAttempts loginAttempts;
    private final TokenVersions tokenVersions;

    @Transactional
    public AuthResponse registerUser(RegisterRequest request) {
        String username = request.getUsername() == null ? "" : request.getUsername().trim();
        String email = request.getEmail() == null ? "" : request.getEmail().trim().toLowerCase();
        String password = request.getPassword() == null ? "" : request.getPassword();

        if (username.length() < 3 || username.length() > 30) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Lo username deve avere tra 3 e 30 caratteri");
        }
        if (!email.matches("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Indirizzo email non valido");
        }
        if (password.length() < 8) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La password deve avere almeno 8 caratteri");
        }
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Questa email è già registrata");
        }
        if (userRepository.existsByUsernameIgnoreCase(username)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Questo username è già in uso");
        }

        User user = User.builder()
                .username(username)
                .email(email)
                .password(passwordHasher.hash(password))
                .emailVerified(false)
                .build();
        User saved = userRepository.save(user);
        // Niente token: si entra dopo aver aperto il link dell'email di conferma
        return AuthResponse.builder()
                .id(saved.getId())
                .username(saved.getUsername())
                .email(saved.getEmail())
                .emailVerified(false)
                .build();
    }

    @Transactional
    public AuthResponse loginUser(LoginRequest request) {
        String email = request.getEmail() == null ? "" : request.getEmail().trim();
        // Stesso messaggio per email inesistente e password sbagliata:
        // non rivela quali email sono registrate
        ResponseStatusException wrong =
                new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Email o password non corretti");

        loginAttempts.checkAllowed(email);
        User user = userRepository.findByEmailIgnoreCase(email).orElse(null);
        if (user == null || !passwordHasher.matches(request.getPassword(), user.getPassword())) {
            loginAttempts.failed(email);
            throw wrong;
        }
        loginAttempts.succeeded(email);

        // Password giusta ma email mai confermata: 403, così l'app propone di rimandare l'email
        if (Boolean.FALSE.equals(user.getEmailVerified())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Prima conferma la tua email: apri il link che ti abbiamo mandato a " + user.getEmail());
        }

        // Account creato prima di BCrypt: sostituisco la password in chiaro con l'hash
        if (passwordHasher.needsUpgrade(user.getPassword())) {
            user.setPassword(passwordHasher.hash(request.getPassword()));
            userRepository.save(user);
        }
        return toResponse(user);
    }

    // Cambio password: tutti gli altri dispositivi escono, questo riceve un token nuovo
    @Transactional
    public AuthResponse changePassword(UUID userId, String current, String next) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
        // 400 e non 401: per l'app un 401 vuol dire "sessione scaduta"
        if (current == null || !passwordHasher.matches(current, user.getPassword())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La password attuale non è corretta");
        }
        if (next == null || next.length() < 8) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La nuova password deve avere almeno 8 caratteri");
        }
        user.setPassword(passwordHasher.hash(next));
        userRepository.save(user);
        tokenVersions.bump(userId);
        return toResponse(userRepository.findById(userId).orElseThrow());
    }

    // "Esci da tutti i dispositivi": nessun token dato finora vale più, compreso quello attuale
    public void logoutEverywhere(UUID userId) {
        tokenVersions.bump(userId);
    }

    private AuthResponse toResponse(User user) {
        return AuthResponse.builder()
                .id(user.getId())
                .username(user.getUsername())
                .email(user.getEmail())
                .emailVerified(true)
                .token(jwtService.createToken(user.getId(),
                        user.getTokenVersion() == null ? 0 : user.getTokenVersion()))
                .build();
    }
}
