class AppConstants {
  AppConstants._();

  static const appName           = 'TeamFlow';
  static const packageName       = 'com.teamflow.app';
  static const functionsRegion   = 'europe-west1';
  static const pinLength         = 6;
  static const overtimeDailyHrs  = 8.0;
  static const overtimeWeeklyHrs = 40.0;
  static const trialDays         = 14;

  // Stripe
  static const stripePublishableKey =
      'pk_test_51TeFwCFpu95jGD2gHVZawZqPxGhdFEPs3K9lA3pxgAzz8anIRoYaBrEkuJcF6og8T9qGYT3x9r0AJAntqSFSmuAL00b8L7Fu07';

  static const stripePriceIds = {
    'starter':    'price_1TeG3r2I4yrtuvQZHH7hH1xM',
    'basic':      'price_1TeG3x2I4yrtuvQZLLodQlzD',
    'standard':   'price_1TeG422I4yrtuvQZK5Rtf5LV',
    'pro':        'price_1TeG472I4yrtuvQZqgFjro9p',
    'business':   'price_1TeG4C2I4yrtuvQZqinxlqRF',
    'enterprise': 'price_1TeG4H2I4yrtuvQZaGV8xtD6',
  };

  static const planLimits = {
    'starter': 20, 'basic': 50, 'standard': 100,
    'pro': 150, 'business': 300, 'enterprise': 999999,
  };

  static const planPrices = {
    'starter': 19, 'basic': 39, 'standard': 69,
    'pro': 99, 'business': 149, 'enterprise': 199,
  };

  static String planForCount(int count) {
    if (count <= 20)  return 'starter';
    if (count <= 50)  return 'basic';
    if (count <= 100) return 'standard';
    if (count <= 150) return 'pro';
    if (count <= 300) return 'business';
    return 'enterprise';
  }
}
