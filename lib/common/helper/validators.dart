class Validators {
  /// Converts a Google display name to the first whitespace-delimited name
  /// accepted by the username onboarding field.
  static String normalizeGoogleUsername(String? displayName) {
    final trimmedName = displayName?.trim() ?? '';
    if (trimmedName.isEmpty) return '';
    return trimmedName.split(RegExp(r'\s+')).first;
  }

  static String? validateUsername(String? value) {
    if (value == null || value.isEmpty) return 'Please enter a username.';
    if (value.length < 3) return 'Username must be at least 3 characters.';
    if (value.length > 20) return 'Username must not exceed 20 characters.';
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
      return 'Only letters, numbers, and underscores are allowed.';
    }
    return null;
  }

  static String? validateEmptyField(String? value) {
    if (value == null || value.isEmpty) return 'This field is required.';
    return null;
  }

  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your email.';
    if (value.length > 254) return 'Email must not exceed 254 characters.';
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your password.';
    if (value.length < 12) return 'Password must be at least 12 characters.';
    if (!value.contains(RegExp(r'[A-Z]'))) {
      return 'Password must contain at least one uppercase letter.';
    }
    if (!value.contains(RegExp(r'[a-z]'))) {
      return 'Password must contain at least one lowercase letter.';
    }
    if (!value.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'))) {
      return 'Password must contain at least one special character.';
    }
    return null;
  }

  static String? validateName(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your full name.';
    if (value.length < 2) return 'Name must be at least 2 characters.';
    if (!RegExp(
      r"^[a-zA-Z]+(([',. -][a-zA-Z ])?[a-zA-Z]*)*$",
    ).hasMatch(value)) {
      return 'Name contains invalid characters.';
    }
    return null;
  }

  static String? validatePhoneNumber(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your phone number.';
    }
    final cleaned = value.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.length < 11) return 'Enter a valid phone number (11 digits).';
    if (cleaned.length > 12) return 'Phone number must not exceed (12 digits).';
    return null;
  }

  static String? validateStrongPassword(String? value) {
    return validatePassword(value);
  }

  static String? validateConfirmPassword(
    String? value,
    String originalPassword,
  ) {
    if (value == null || value.isEmpty) return 'Please confirm your password.';
    if (value != originalPassword) return 'Passwords do not match.';
    return null;
  }
}
