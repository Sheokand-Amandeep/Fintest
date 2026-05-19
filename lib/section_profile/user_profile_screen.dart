import 'package:flutter/material.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

class UserProfileScreen extends StatefulWidget {
  final AuthController authController;

  const UserProfileScreen({super.key, required this.authController});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final Map<AppPermission, String> _permissionNameCache = {};

  Future<void> _handleRoleSwitch(UserRole targetRole) async {
    if (targetRole == widget.authController.currentRole) return;

    // Check if password is required (switching to Admin or Power User)
    if (targetRole == UserRole.admin || targetRole == UserRole.powerUser) {
      bool success = await widget.authController.authenticateWithBiometrics(
        reason: 'Authenticate to switch to ${targetRole.displayName}',
      );

      if (!success) {
        success = await _showPasswordDialog(targetRole);
      }

      if (!success) return;
    }

    await widget.authController.setRole(targetRole);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Switched to ${targetRole.displayName} mode"),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<bool> _showPasswordDialog(UserRole role) async {
    _passwordController.clear();
    final roleName = role.displayName;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Enter Password"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Switching to $roleName requires a password."),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                labelText: "Password",
                hintText: "Enter password for $roleName",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onSubmitted: (_) => Navigator.pop(context, true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Confirm"),
          ),
        ],
      ),
    );

    if (result == true) {
      // In a real app, this would be a secure check.
      // For this implementation, we use a simple hardcoded password as requested.
      final password = _passwordController.text;
      if (widget.authController.verifyPassword(role, password)) return true;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Incorrect password"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
    return false;
  }

  Future<void> _showResetPasswordDialog() async {
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
    final currentRole = widget.authController.currentRole;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          "Reset Password",
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Change password for ${currentRole.displayName}"),
              const SizedBox(height: 16),
              TextField(
                controller: _currentPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "Current Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "New Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "Confirm New Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              final currentPass = _currentPasswordController.text;
              final newPass = _newPasswordController.text;
              final confirmPass = _confirmPasswordController.text;

              if (!widget.authController.verifyPassword(
                currentRole,
                currentPass,
              )) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Incorrect current password"),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              if (newPass.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("New password cannot be empty"),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              if (newPass != confirmPass) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("New passwords do not match"),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              await widget.authController.updatePassword(currentRole, newPass);
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Password updated successfully"),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text("Change Password"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "User Profile",
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      body: ListenableBuilder(
        listenable: widget.authController,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildUserCard(colorScheme),
                const SizedBox(height: 24),
                Text(
                  "Switch Role",
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _buildRoleSwitcher(),
                const SizedBox(height: 32),
                Text(
                  "Security",
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: SwitchListTile(
                    title: const Text(
                      "App-Wide Biometric Lock",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      "Require biometric authentication when opening the app",
                    ),
                    value: widget.authController.appLockEnabled,
                    onChanged: (value) async {
                      if (value) {
                        // Verify before enabling
                        final success = await widget.authController
                            .authenticateWithBiometrics(
                              reason: 'Verify identity to enable app lock',
                            );
                        if (!success && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Biometric verification failed"),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }
                      }
                      await widget.authController.setAppLockEnabled(value);
                    },
                    secondary: Icon(
                      Icons.fingerprint_rounded,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                if (widget.authController.currentRole == UserRole.admin ||
                    widget.authController.currentRole ==
                        UserRole.powerUser) ...[
                  Text(
                    "Permissions Matrix",
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Overview of rights for each user class",
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildPermissionsTable(colorScheme),
                  const SizedBox(height: 40),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildUserCard(ColorScheme colorScheme) {
    final currentRole = widget.authController.currentRole;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.1)),
      ),
      color: colorScheme.primaryContainer.withValues(alpha: 0.2),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            CircleAvatar(
              radius: 35,
              backgroundColor: colorScheme.primary,
              child: const Icon(
                Icons.person_rounded,
                size: 40,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Current Session",
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    currentRole.displayName,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Outfit',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      currentRole == UserRole.admin
                          ? "FULL ACCESS"
                          : "RESTRICTED",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: currentRole == UserRole.admin
                            ? Colors.green
                            : Colors.orange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (currentRole == UserRole.admin ||
                currentRole == UserRole.powerUser)
              IconButton(
                onPressed: _showResetPasswordDialog,
                icon: const Icon(Icons.lock_reset_rounded),
                tooltip: "Reset Password",
                style: IconButton.styleFrom(
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.1),
                  foregroundColor: colorScheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleSwitcher() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = (constraints.maxWidth - 24) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: UserRole.values.map((role) {
            final isSelected = widget.authController.currentRole == role;
            return InkWell(
              onTap: () => _handleRoleSwitch(role),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: itemWidth,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      _getRoleIcon(role),
                      color: isSelected
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      role.displayName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isSelected
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  IconData _getRoleIcon(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return Icons.admin_panel_settings_rounded;
      case UserRole.powerUser:
        return Icons.bolt_rounded;
      case UserRole.user:
        return Icons.person_rounded;
      case UserRole.guest:
        return Icons.visibility_rounded;
    }
  }

  bool _canDelegate(UserRole targetRole, AppPermission permission) {
    final currentRole = widget.authController.currentRole;
    if (targetRole == UserRole.admin) return false;

    if (currentRole == UserRole.admin) {
      return true;
    } else if (currentRole == UserRole.powerUser) {
      if (targetRole == UserRole.powerUser) return false;
      return widget.authController.roleHasPermission(currentRole, permission);
    }
    return false;
  }

  Widget _buildPermissionsTable(ColorScheme colorScheme) {
    final allPermissions = AppPermission.values.toList();
    final currentRole = widget.authController.currentRole;

    // Only show columns for roles that the current user can modify
    final displayRoles = UserRole.values.where((role) {
      if (currentRole == UserRole.admin) {
        return role != UserRole.admin;
      } else if (currentRole == UserRole.powerUser) {
        return role != UserRole.admin && role != UserRole.powerUser;
      }
      return false;
    }).toList();

    final permissions = currentRole == UserRole.admin
        ? allPermissions
        : allPermissions
              .where(
                (p) => widget.authController.roleHasPermission(currentRole, p),
              )
              .toList();

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(
              colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            ),
            columnSpacing: 24,
            columns: [
              const DataColumn(
                label: Text(
                  "Permission",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              ...displayRoles.map(
                (role) => DataColumn(
                  label: Text(
                    role.displayName.split(' ')[0], // Short name
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: widget.authController.currentRole == role
                          ? colorScheme.primary
                          : null,
                    ),
                  ),
                ),
              ),
            ],
            rows: permissions.map((p) {
              return DataRow(
                cells: [
                  DataCell(Text(_formatPermissionName(p))),
                  ...displayRoles.map((role) {
                    final has = widget.authController.roleHasPermission(
                      role,
                      p,
                    );
                    final canEdit = _canDelegate(role, p);

                    return DataCell(
                      Center(
                        child: canEdit
                            ? Checkbox(
                                value: has,
                                onChanged: (value) {
                                  widget.authController.togglePermission(
                                    role,
                                    p,
                                  );
                                },
                                activeColor: colorScheme.primary,
                              )
                            : Icon(
                                has
                                    ? Icons.check_circle_rounded
                                    : Icons.cancel_rounded,
                                size: 18,
                                color: has
                                    ? Colors.green
                                    : Colors.red.withValues(alpha: 0.3),
                              ),
                      ),
                    );
                  }),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  String _formatPermissionName(AppPermission permission) {
    if (_permissionNameCache.containsKey(permission)) {
      return _permissionNameCache[permission]!;
    }
    final name = permission.name;
    final result = name.replaceAllMapped(
      RegExp(r'([A-Z])'),
      (match) => ' ${match.group(0)}',
    );
    final formatted = result[0].toUpperCase() + result.substring(1);
    _permissionNameCache[permission] = formatted;
    return formatted;
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}
