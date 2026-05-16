part of 'role_selection_cubit.dart';

enum UserRole { teacher, student }

class RoleSelectionState extends Equatable {
  final UserRole? selectedRole;
  final bool isConfirmed;

  const RoleSelectionState({this.selectedRole, this.isConfirmed = false});

  RoleSelectionState copyWith({UserRole? selectedRole, bool? isConfirmed}) {
    return RoleSelectionState(
      selectedRole: selectedRole ?? this.selectedRole,
      isConfirmed: isConfirmed ?? this.isConfirmed,
    );
  }

  @override
  List<Object?> get props => [selectedRole, isConfirmed];
}
