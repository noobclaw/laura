# TapTap international build only (-Ptapio=true).
# MainActivity loads the bridge by name, so R8 must keep it.
-keep class com.laura.spinmower.TapIapBridge { *; }
-keep class com.taptap.** { *; }
# Optional classes the payment SDK's Stripe / JOSE / BouncyCastle dependencies reference but do not need on Android.
-dontwarn com.google.crypto.tink.**
-dontwarn com.stripe.android.connections.**
-dontwarn javax.naming.**
-dontwarn org.bouncycastle.**
-dontwarn com.nimbusds.**
# Build-time annotations of the TapTap SDK (service manager / startup) that are not shipped at runtime.
-dontwarn com.taptap.**
-dontwarn **.startup.annotation.**
-dontwarn com.taptap.sdk.servicemanager.annotation.**
