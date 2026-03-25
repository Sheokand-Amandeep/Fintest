class CurrencyFormatter {
  static String format(double amount) {
    // Handle negative zero and rounding
    double absoluteAmount = amount.abs();
    if (absoluteAmount < 0.005) absoluteAmount = 0.0;

    String sign = amount < -0.005 ? "-" : "";

    String amountStr = absoluteAmount.toStringAsFixed(2);
    List<String> parts = amountStr.split('.');
    String integerPart = parts[0];
    String decimalPart = parts[1];

    String formattedInteger;
    if (integerPart.length <= 3) {
      formattedInteger = integerPart;
    } else {
      String lastThree = integerPart.substring(integerPart.length - 3);
      String remaining = integerPart.substring(0, integerPart.length - 3);

      String formattedRemaining = "";
      int count = 0;
      for (int i = remaining.length - 1; i >= 0; i--) {
        formattedRemaining = remaining[i] + formattedRemaining;
        count++;
        if (count == 2 && i > 0) {
          formattedRemaining = ",$formattedRemaining";
          count = 0;
        }
      }
      formattedInteger = "$formattedRemaining,$lastThree";
    }

    if (decimalPart == "00") {
      return "$sign$formattedInteger";
    } else {
      // Remove trailing zero if second digit is 0 (e.g., .40 -> .4)
      if (decimalPart.endsWith("0")) {
        decimalPart = decimalPart.substring(0, 1);
      }
      return "$sign$formattedInteger.$decimalPart";
    }
  }
}
