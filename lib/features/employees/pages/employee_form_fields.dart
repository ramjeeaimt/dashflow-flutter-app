import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// The inputs of the forms that add and edit an employee.
class EmployeeFields {
  EmployeeFields._();

  static const _below = EdgeInsets.only(bottom: AppSpace.m);

  static String? required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Required' : null;

  static Widget pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      Gap.m,
      Expanded(child: right),
    ],
  );

  static Widget text(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => Padding(
    padding: _below,
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      validator: validator ?? required,
      decoration: InputDecoration(labelText: label),
    ),
  );

  /// One of [options], which the server sends as `{id, name}`, or none.
  static Widget choice(
    String label,
    List<Map> options, {
    String? selected,
    required ValueChanged<String?> onChanged,
  }) {
    final ids = {for (final option in options) '${option['id']}'};
    return Padding(
      padding: _below,
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: ids.contains(selected) ? selected : null,
        decoration: InputDecoration(labelText: '$label (optional)'),
        items: [
          const DropdownMenuItem(child: Text('None')),
          for (final option in options)
            DropdownMenuItem(
              value: '${option['id']}',
              child: Text('${option['name']}', overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  /// Opens a date or time picker.
  static Widget picker(
    String label,
    String value,
    IconData icon,
    VoidCallback onTap,
  ) => Padding(
    padding: _below,
    child: InkWell(
      onTap: onTap,
      child: InputDecorator(
        isEmpty: value.isEmpty,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(icon, size: AppSize.iconSmall),
        ),
        child: Text(value, maxLines: 1, style: AppText.body),
      ),
    ),
  );
}
