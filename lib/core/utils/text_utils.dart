/// Utility functions for text manipulation.
class TextUtils {
  TextUtils._();

  /// Shorten location text to a maximum length with ellipsis.
  static String shortenLocationText(String location, {int maxLength = 30}) {
    if (location.length <= maxLength) return location;
    return '${location.substring(0, maxLength - 3)}...';
  }

  /// Format phone number for display.
  static String formatPhoneNumber(String phoneNumber) {
    String formattedPhone = phoneNumber.trim();

    if (!formattedPhone.startsWith('+')) {
      if (formattedPhone.startsWith('0')) {
        // Remove leading 0 and add +63
        formattedPhone = '+63${formattedPhone.substring(1)}';
      } else if (formattedPhone.startsWith('63')) {
        // Add + prefix
        formattedPhone = '+$formattedPhone';
      } else {
        // Assume it's a local number, add +63
        formattedPhone = '+63$formattedPhone';
      }
    }

    return formattedPhone;
  }
}

