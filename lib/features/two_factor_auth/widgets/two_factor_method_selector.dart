import 'package:flutter/material.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';

/// Method selector for choosing 2FA method
class TwoFactorMethodSelector extends StatefulWidget {
  final TwoFactorMethod? selectedMethod;
  final List<TwoFactorMethod>? methods;
  final ValueChanged<TwoFactorMethod> onMethodSelected;
  final bool showDescriptions;

  const TwoFactorMethodSelector({
    super.key,
    this.selectedMethod,
    this.methods,
    required this.onMethodSelected,
    this.showDescriptions = true,
  });

  @override
  State<TwoFactorMethodSelector> createState() =>
      _TwoFactorMethodSelectorState();
}

class _TwoFactorMethodSelectorState extends State<TwoFactorMethodSelector> {
  late TwoFactorMethod _selectedMethod;

  @override
  void initState() {
    super.initState();
    _selectedMethod = widget.selectedMethod ?? TwoFactorMethod.totp;
  }

  @override
  Widget build(BuildContext context) {
    return RadioGroup<TwoFactorMethod>(
      groupValue: _selectedMethod,
      onChanged: (value) {
        if (value != null) {
          setState(() => _selectedMethod = value);
          widget.onMethodSelected(value);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose a verification method',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Select how you want to receive verification codes',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).disabledColor,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          ..._buildMethodOptions(),
        ],
      ),
    );
  }

  List<Widget> _buildMethodOptions() {
    final methods = widget.methods ?? TwoFactorMethod.values;
    final options = <Widget>[];

    for (final method in methods) {
      options.add(
        _buildMethodOption(method),
      );
      options.add(const SizedBox(height: AppSpacing.sm));
    }

    return options;
  }

  Widget _buildMethodOption(TwoFactorMethod method) {
    final isSelected = _selectedMethod == method;
    return RadioListTile<TwoFactorMethod>(
      value: method,
      title: Text(method.methodDisplayName),
      subtitle: widget.showDescriptions
          ? Text(method.methodDescription)
          : null,
      secondary: Icon(method.methodIcon),
      activeColor: Theme.of(context).colorScheme.primary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey[300]!,
        ),
      ),
    );
  }

  void _selectMethod(TwoFactorMethod method) {
    setState(() {
      _selectedMethod = method;
    });
    widget.onMethodSelected(method);
  }
}

/// Method comparison table
class TwoFactorMethodComparison extends StatelessWidget {
  const TwoFactorMethodComparison({super.key});

  @override
  Widget build(BuildContext context) {
    final methods = TwoFactorMethod.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Compare Verification Methods',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Table(
              border: TableBorder.all(color: Colors.grey[300]!),
              columnWidths: const {
                0: FixedColumnWidth(100),
                1: FlexColumnWidth(),
                2: FlexColumnWidth(),
                3: FlexColumnWidth(),
              },
              children: [
                _buildTableRow(context,
                    ['Feature', ...methods.map((m) => m.methodDisplayName)],
                    isHeader: true),
                _buildTableRow(
                    context, ['Security Level', 'High', 'High', 'Medium']),
                _buildTableRow(
                    context, ['Ease of Use', 'Medium', 'High', 'High']),
                _buildTableRow(context, ['Requires App', 'Yes', 'Yes', 'No']),
                _buildTableRow(
                    context, ['Backup Required', 'Yes', 'Yes', 'No']),
                _buildTableRow(context, ['Works Offline', 'Yes', 'Yes', 'No']),
              ],
            ),
          ),
        ),
      ],
    );
  }

  TableRow _buildTableRow(BuildContext context, List<String> cells,
      {bool isHeader = false}) {
    return TableRow(
      children: cells.map((cell) {
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            cell,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
                ),
            textAlign: TextAlign.center,
          ),
        );
      }).toList(),
    );
  }
}

/// Method icon and label
class TwoFactorMethodLabel extends StatelessWidget {
  final TwoFactorMethod method;
  final double iconSize;

  const TwoFactorMethodLabel({
    super.key,
    required this.method,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(method.methodIcon,
            size: iconSize, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.xs),
        Text(
          method.methodDisplayName,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}
