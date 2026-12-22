import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../view_models/profile_view_model.dart';
import '../../view_models/score_sync_controller.dart';

Future<void> showNicknameDialog(BuildContext context) {
  final name = context.read<ProfileViewModel>().player?.displayName;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NicknameDialog(name: name),
  );
}

class _NicknameDialog extends StatefulWidget {
  const _NicknameDialog({this.name});

  final String? name;

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final error = await context.read<ProfileViewModel>().saveNickname(
      _name.text,
    );
    if (!mounted) return;
    if (error == null) {
      // Without a connection this keeps retrying until the name is uploaded.
      unawaited(context.read<ScoreSyncController>().sync());
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(
          widget.name == null ? 'Choose a nickname' : 'Edit nickname',
        ),
        content: Form(
          key: _form,
          child: TextFormField(
            controller: _name,
            autofocus: true,
            readOnly: _saving,
            textInputAction: TextInputAction.done,
            validator: ProfileViewModel.validateNickname,
            onFieldSubmitted: (_) => _save(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Nickname',
              helperText: '3–15 characters, unique to you',
              helperMaxLines: 2,
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }
}
