package com.cinemapp.dto.user;

public record ChangePasswordRequest(String currentPassword, String newPassword) {
}
