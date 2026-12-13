import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_icon_button.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/screens/start_screen.dart';
import 'package:oaks_legacy/utils/colors.dart';
import 'package:oaks_legacy/utils/functions.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

class PkmAccountIcon extends StatefulWidget {
  final String? resetCode;
  final Function()? callBack;

  /// Pins itself to the top center. The home bar passes false and places it.
  final bool overlay;

  const PkmAccountIcon({
    super.key,
    this.resetCode,
    this.callBack,
    this.overlay = true,
  });

  @override
  State<PkmAccountIcon> createState() => _PkmAccountIconState();
}

bool isUserLogged = false;
bool isLoginBoxVisible = false;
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

class _PkmAccountIconState extends State<PkmAccountIcon> {
  ThemeData _authTheme(BuildContext context) {
    return ThemeData(
      scaffoldBackgroundColor: kDexPanel,
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: TextStyle(color: cTextFieldPlaceholderTextColor),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: cTextFieldBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: cTextFieldBorderColor),
        ),
        errorStyle: TextStyle(color: cErrorTextColor),
        errorBorder: OutlineInputBorder(
          borderSide: BorderSide(color: cTextFieldErrorBorderColor),
        ),
        prefixIconColor: cIconAltColor,
      ),
      textTheme: Theme.of(context).textTheme.copyWith(
            bodyLarge: TextStyle(color: cTextFieldTextColor),
          ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all<Color>(cTextButtonTextColor),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all<Color>(cButtonConfirmTextColor),
          backgroundColor: WidgetStateProperty.all<Color>(cButtonConfirmColor),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final open = isLoginBoxVisible || widget.resetCode != null;
    final width = MediaQuery.sizeOf(context).width;
    final formWidth = width < 360 ? width - 24 : 320.0;
    final panel = Theme(
      data: _authTheme(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DexIconButton(
            tooltip: open
                ? 'Close'
                : isUserLogged
                    ? 'Account'
                    : 'Sign in',
            icon: open ? Icons.close : Icons.person_outline,
            color: isUserLogged && !open ? kDexMint : kDexCream,
            onTap: () => setState(() {
              isLoginBoxVisible = !isLoginBoxVisible;
            }),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Material(
                color: kDexPanel,
                elevation: 16,
                shadowColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0x24FFFADE)),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  width: formWidth,
                  child: (widget.resetCode != null)
                      ? resetPassword(widget.resetCode)
                      : (isUserLogged)
                          ? logout()
                          : login(),
                ),
              ),
            ),
        ],
      ),
    );

    final placed = SizedBox(
      width: open ? formWidth : 44,
      child: panel,
    );
    if (!widget.overlay) return placed;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: placed,
      ),
    );
  }

//https://gfoeebribnlwseyepwlx.supabase.co/auth/v1/verify?token=pkce_9aaa35c2a47249b43fdcbb3a9b252557ab6a1b0598832f4aa419e49f&type=signup&redirect_to=https://oaks-legacy.vercel.app
  login() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: SupaEmailAuth(
          // redirectTo: 'https://oaks-legacy.vercel.app/?signup=complete',
          onError: (error) {
            showSnackbar(context, error.toString(), error: true);
          },
          onPasswordResetEmailSent: (_) {
            setState(() {
              logUser(null);
              isLoginBoxVisible = false;
            });
            showSnackbar(context, 'Reset password email sent!', success: true);
            widget.callBack!();
          },
          onSignInComplete: (response) {
            setState(() {
              logUser(response.user!.id);
              isLoginBoxVisible = false;
            });
            widget.callBack!();
          },
          onSignUpComplete: (response) {
            setState(() {
              logUser(null);
              isLoginBoxVisible = false;
            });
            showSnackbar(context, 'Confirmation email sent!', success: true);
            widget.callBack!();
          },
          // metadataFields: [
          //   MetaDataField(
          //     prefixIcon: const Icon(Icons.person),
          //     label: 'Username',
          //     key: 'username',
          //     validator: (val) {
          //       if (val == null || val.isEmpty) {
          //         return 'Please enter something';
          //       }
          //       return null;
          //     },
          //   ),
          // ],
        ),
    );
  }

  logout() {
    return SizedBox(
      width: double.infinity,
      child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              DefaultTextStyle(
                style: TextStyle(
                  color: cTextFieldTextColor,
                  fontSize: 15,
                ),
                child: Text(
                  '(${Supabase.instance.client.auth.currentUser!.email.toString()})',
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  await Supabase.instance.client.auth.signOut();
                  setState(() {
                    logUser(null);
                    isLoginBoxVisible = false;
                  });
                  widget.callBack!();
                },
                child: const Text("Logout"),
              ),
            ],
          )),
    );
  }

  resetPassword(resetCode) {
    isLoginBoxVisible = true;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: SupaResetPassword(
          accessToken: resetCode,
          onSuccess: (UserResponse response) {
            setState(() {
              logUser(response.user!.id);
              isLoginBoxVisible = false;
            });
            navigate();
          },
          onError: (error) {
            showSnackbar(context, error.toString(), error: true);
          },
        ),
    );
  }

  navigate() {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) {
          return const StartScreen();
        },
      ),
    );
  }
}
