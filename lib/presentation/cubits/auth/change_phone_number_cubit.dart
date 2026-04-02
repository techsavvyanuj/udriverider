import 'package:ride_on/data/repositories/auth_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/check_mobile.dart';

abstract class ChangePhoneState extends Equatable {
  @override
  List<Object?> get props => [];
}

class ChangePhoneInitial extends ChangePhoneState {}

class ChangePhoneLoading extends ChangePhoneState {}

class ChangePhoneSuccess extends ChangePhoneState {
  final CheckMobileModel checkMobileModel;

  ChangePhoneSuccess(
    this.checkMobileModel,
  );

  @override
  List<Object?> get props => [
        checkMobileModel,
      ];
}

class ChangePhoneFailure extends ChangePhoneState {
  final String error;

  ChangePhoneFailure(this.error);

  @override
  List<Object?> get props => [error];
}

class ChangePhoneOtpSent extends ChangePhoneState {
  final String verificationId;
  final String phone;
  ChangePhoneOtpSent(this.verificationId, this.phone);
  @override
  List<Object?> get props => [verificationId, phone];
}

class ChangePhoneCubits extends Cubit<ChangePhoneState> {
  final AuthRepository repository;
  ChangePhoneCubits(this.repository) : super(ChangePhoneInitial());
  Future<void> changePhone({
    String? phone,
    String? phoneCountry,
    String? defaultCuntry,
  }) async {
    try {
      emit(ChangePhoneLoading());
      
      String fullPhoneNumber = phone!.startsWith("+") ? phone : "$phoneCountry$phone";

      await repository.verifyPhoneNumber(
        phoneNumber: fullPhoneNumber,
        onCodeSent: (verificationId) {
          emit(ChangePhoneOtpSent(verificationId, phone));
        },
        onVerificationFailed: (e) {
          emit(ChangePhoneFailure(e.message ?? "Verification failed"));
        },
        onVerificationCompleted: (credential) async {
          // Automatic verification handling
        },
      );
    } catch (e) {
      emit(ChangePhoneFailure("Something went wrong"));
    }
  }
}
