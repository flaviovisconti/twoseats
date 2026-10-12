package com.cinemapp.service;

import com.cinemapp.dto.auth.AuthResponse;
import com.cinemapp.dto.auth.LoginRequest;
import com.cinemapp.dto.auth.RegisterRequest;
import com.cinemapp.entity.User;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.security.JwtService;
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
                .build();
        User saved = userRepository.save(user);
        return toResponse(saved);
    }

    @Transactional
    public AuthResponse loginUser(LoginRequest request) {
        String email = request.getEmail() == null ? "" : request.getEmail().trim();
        // Stesso messaggio per email inesistente e password sbagliata:
        // non rivela quali email sono registrate
        ResponseStatusException wrong =
                new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Email o password non corretti");

        User user = userRepository.findByEmailIgnoreCase(email).orElseThrow(() -> wrong);
        if (!passwordHasher.matches(request.getPassword(), user.getPassword())) {
            throw wrong;
        }

        // Account creato prima di BCrypt: sostituisco la password in chiaro con l'hash
        if (passwordHasher.needsUpgrade(user.getPassword())) {
            user.setPassword(passwordHasher.hash(request.getPassword()));
            userRepository.save(user);
        }
        return toResponse(user);
    }

    private AuthResponse toResponse(User user) {
        return AuthResponse.builder()
                .id(user.getId())
                .username(user.getUsername())
                .email(user.getEmail())
                .token(jwtService.createToken(user.getId()))
                .build();
    }
}
