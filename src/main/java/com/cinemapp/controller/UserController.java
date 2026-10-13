package com.cinemapp.controller;

import com.cinemapp.dto.auth.AuthResponse;
import com.cinemapp.dto.auth.EmailRequest;
import com.cinemapp.dto.auth.LoginRequest;
import com.cinemapp.dto.auth.RegisterRequest;
import com.cinemapp.dto.auth.ResetPasswordRequest;
import com.cinemapp.service.AccountEmailService;
import com.cinemapp.service.UserService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.net.URI;

@RestController
@RequiredArgsConstructor
public class UserController {
    private final UserService userService;
    private final AccountEmailService accountEmailService;

    // Crea l'account e manda l'email di conferma; il token arriva solo dopo la conferma
    @PostMapping("/api/auth/register")
    public ResponseEntity<AuthResponse> register(@RequestBody RegisterRequest request) {
        AuthResponse response = userService.registerUser(request);
        accountEmailService.sendVerification(response.getId());
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @PostMapping("/api/auth/login")
    public ResponseEntity<AuthResponse> login(@RequestBody LoginRequest request) {
        AuthResponse response = userService.loginUser(request);
        return ResponseEntity.ok(response);
    }

    @PostMapping("/api/auth/resend-verification")
    public ResponseEntity<Void> resendVerification(@RequestBody EmailRequest request) {
        accountEmailService.resendVerification(request.email());
        return ResponseEntity.noContent().build();
    }

    // Il link dell'email: conferma e torna all'app web, che mostra l'esito
    @GetMapping("/api/auth/verify-email")
    public ResponseEntity<Void> verifyEmail(@RequestParam(required = false) String token) {
        boolean ok = accountEmailService.verify(token) == AccountEmailService.VerifyResult.OK;
        return ResponseEntity.status(HttpStatus.FOUND)
                .location(URI.create(ok ? "/?email=confermata" : "/?email=link-non-valido"))
                .build();
    }

    @PostMapping("/api/auth/forgot-password")
    public ResponseEntity<Void> forgotPassword(@RequestBody EmailRequest request) {
        accountEmailService.requestReset(request.email());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/auth/reset-password")
    public ResponseEntity<Void> resetPassword(@RequestBody ResetPasswordRequest request) {
        accountEmailService.resetPassword(request.token(), request.password());
        return ResponseEntity.noContent().build();
    }
}
