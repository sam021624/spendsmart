import 'package:flutter_riverpod/legacy.dart';
import 'package:spendsmart/services/profile_service.dart';

// ---------------------------------------------------------------------------
// ProfileEditState
// ---------------------------------------------------------------------------

class ProfileEditState {
  final String username;
  final String phoneNumber;
  final String? usernameError;
  final String? phoneError;
  final bool isLoading;
  final bool isSuccess;
  final String? generalError;

  const ProfileEditState({
    this.username = '',
    this.phoneNumber = '',
    this.usernameError,
    this.phoneError,
    this.isLoading = false,
    this.isSuccess = false,
    this.generalError,
  });

  ProfileEditState copyWith({
    String? username,
    String? phoneNumber,
    String? usernameError,
    String? phoneError,
    bool? isLoading,
    bool? isSuccess,
    String? generalError,
    bool clearUsernameError = false,
    bool clearPhoneError = false,
    bool clearGeneralError = false,
  }) =>
      ProfileEditState(
        username: username ?? this.username,
        phoneNumber: phoneNumber ?? this.phoneNumber,
        usernameError:
            clearUsernameError ? null : (usernameError ?? this.usernameError),
        phoneError: clearPhoneError ? null : (phoneError ?? this.phoneError),
        isLoading: isLoading ?? this.isLoading,
        isSuccess: isSuccess ?? this.isSuccess,
        generalError:
            clearGeneralError ? null : (generalError ?? this.generalError),
      );
}

// ---------------------------------------------------------------------------
// ProfileEditNotifier
// ---------------------------------------------------------------------------

class ProfileEditNotifier extends StateNotifier<ProfileEditState> {
  final ProfileService _profileService;

  ProfileEditNotifier({ProfileService? profileService})
      : _profileService = profileService ?? ProfileService(),
        super(const ProfileEditState());

  /// Updates the username field and clears any existing username error.
  void setUsername(String value) {
    state = state.copyWith(
      username: value,
      clearUsernameError: true,
      clearGeneralError: true,
    );
  }

  /// Updates the phone number field and clears any existing phone error.
  void setPhoneNumber(String value) {
    state = state.copyWith(
      phoneNumber: value,
      clearPhoneError: true,
      clearGeneralError: true,
    );
  }

  /// Submits the profile update for the given [uid].
  ///
  /// Calls [ProfileService.updateProfile] with the current field values.
  /// Sets loading state during the operation, and on completion sets either
  /// [isSuccess] or field-specific / general error states.
  Future<void> submit(String uid) async {
    state = state.copyWith(
      isLoading: true,
      isSuccess: false,
      clearUsernameError: true,
      clearPhoneError: true,
      clearGeneralError: true,
    );

    try {
      await _profileService.updateProfile(
        uid: uid,
        username: state.username,
        phoneNumber: state.phoneNumber,
      );

      state = state.copyWith(isLoading: false, isSuccess: true);
    } on ArgumentError catch (e) {
      final message = e.message as String? ?? '';

      // Route the error to the appropriate field based on the message content
      if (message.toLowerCase().contains('username')) {
        state = state.copyWith(isLoading: false, usernameError: message);
      } else if (message.toLowerCase().contains('phone')) {
        state = state.copyWith(isLoading: false, phoneError: message);
      } else {
        state = state.copyWith(isLoading: false, generalError: message);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        generalError: 'Failed to update profile. Please try again.',
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

final profileEditProvider =
    StateNotifierProvider.autoDispose<ProfileEditNotifier, ProfileEditState>(
  (ref) => ProfileEditNotifier(),
);
