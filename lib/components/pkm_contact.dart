import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_icon_button.dart';
import 'package:oaks_legacy/components/pkm_drop_down.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/database_manager.dart';
import 'package:oaks_legacy/models/message.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/utils/extensions.dart';
import 'package:oaks_legacy/utils/functions.dart';

class PkmContactIcon extends StatefulWidget {
  final String? resetCode;

  const PkmContactIcon({
    super.key,
    this.resetCode,
  });

  @override
  State<PkmContactIcon> createState() => _PkmContactIconState();
}

bool isUserLogged = false;
bool displayNews = false;
void logUser(id) {
  if (id != null) {
    isUserLogged = true;
    loggedUserId = id;
  } else {
    isUserLogged = false;
    loggedUserId = '';
  }
  DataManager.setUserPreferences();
}

class _PkmContactIconState extends State<PkmContactIcon> {
  String selectedValue = '';
  String message = '';

  Future<bool> sendEmail(String title, String message) async {
    List<Message> messages = await DatabaseManager.getMessages();

    final String today = DateTime.now().toString().formatDateTime();

    var count = messages.where((element) => element.date == today).toList();

    if (count.length < kMaxNumberOfMessagesDaily) {
      Message msg = Message(
        type: title,
        content: message,
        date: DateTime.now().toString(),
      );
      await DatabaseManager.saveMessage(msg);
      return true;
    }
    return false;
  }

  Future<void> _send(BuildContext context) async {
    if (selectedValue.isEmpty || message.isEmpty) {
      showSnackbar(context, 'Both fields need to be filled.', error: true);
      return;
    }
    final sent = await sendEmail(selectedValue, message);
    if (!context.mounted) return;
    showSnackbar(
      context,
      sent ? 'Message sent successfully!' : 'Daily limit reached',
      success: sent,
      error: !sent,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DexIconButton(
      icon: Icons.mail_outline,
      tooltip: 'Contact',
      onTap: () {
        showDialog(
          context: context,
          barrierColor: const Color(0x9E080812),
          builder: (context) {
            return StatefulBuilder(
              builder: (context, setState) {
                return Dialog(
                  insetPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  backgroundColor: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Material(
                      color: kDexPanel,
                      elevation: 16,
                      shadowColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: Color(0x24FFFADE)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Contact',
                                      style: TextStyle(
                                        fontFamily: 'SigmarOne',
                                        color: kDexCream,
                                        fontSize: 26,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Close',
                                    onPressed: () => Navigator.pop(context),
                                    icon: const Icon(Icons.close,
                                        color: kDexCream),
                                  ),
                                ],
                              ),
                            ),
                            PkmDropDown2(
                              value: selectedValue,
                              hintText: 'What is this about?',
                              onTap: (value) {
                                setState(() => selectedValue = value);
                              },
                              items: ['Bug', 'Suggestion', 'Question', 'Other']
                                  .map((item) => DropdownMenuItem(
                                        value: item,
                                        child: Text(
                                          item,
                                          style: const TextStyle(
                                            color: kDexCream,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              child: TextField(
                                minLines: 5,
                                maxLines: 5,
                                cursorColor: kDexMint,
                                onChanged: (value) => message = value,
                                decoration: InputDecoration(
                                  hintText: 'Your message',
                                  hintStyle: const TextStyle(color: kDexMuted),
                                  filled: true,
                                  fillColor: Colors.black.withValues(alpha: 0.28),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Color(0x47FFFADE)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: kDexMint, width: 2),
                                  ),
                                  contentPadding: const EdgeInsets.all(12),
                                ),
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.35,
                                  color: kDexCream,
                                ),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: kDexConfirm,
                                    foregroundColor: kDexConfirmInk,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 12),
                                  ),
                                  onPressed: () => _send(context),
                                  icon: const Icon(Icons.send, size: 18),
                                  label: const Text(
                                    'Send',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
