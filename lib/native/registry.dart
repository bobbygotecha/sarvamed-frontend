import 'package:flutter/widgets.dart';

import 'screens/add_record.dart';
import 'screens/record_viewer.dart';
import 'screens/home.dart';
import 'screens/account.dart';
import 'screens/account_details.dart';
import 'screens/analysis.dart';
import 'screens/consults.dart';
import 'screens/rx_quote.dart';
import 'screens/doctors.dart';
import 'screens/doses.dart';
import 'screens/family_hub.dart';
import 'screens/med_detail.dart';
import 'screens/orders.dart';
import 'screens/records.dart';
import 'screens/rx_camera.dart';
import 'screens/rx_cart.dart';
import 'screens/rx_paying.dart';
import 'screens/rx_placed.dart';
import 'screens/rx_delivered.dart';
import 'screens/rx_problems.dart';
import 'screens/health_ids.dart';
import 'screens/invoice.dart';
import 'screens/labs.dart';
import 'screens/login.dart';
import 'screens/order_detail.dart';
import 'screens/notifications.dart';
import 'screens/addresses.dart';
import 'screens/onboarding.dart';
import 'screens/payments.dart';
import 'screens/pharmacy.dart';
import 'screens/profile.dart';
import 'screens/referral.dart';
import 'screens/refill.dart';
import 'screens/rx_review.dart';
import 'screens/settings_misc.dart';
import 'screens/states.dart';
import 'screens/wallet.dart';
import 'screens/wallet_add.dart';
import 'screens/rx_viewer.dart';
import 'screens/rx_track.dart';
import 'screens/rx_upload.dart';
import 'screens/rx_verify.dart';
import 'screens/search.dart';
import 'screens/cabinet.dart';
import 'screens/compare.dart';
import 'screens/visit_prep.dart';

/// Screens rebuilt natively, by design name. Everything else still renders
/// from the design until its native version lands here.
final Map<String, WidgetBuilder> nativeScreens = {
  'Home': (_) => const HomeScreen(),
  'Orders': (_) => const OrdersScreen(),
  'FamilyHub': (_) => const FamilyHubScreen(),
  'Records': (_) => const RecordsScreen(),
  'Account': (_) => const AccountScreen(),
  'Search': (_) => const SearchScreen(),
  'OrderSearch': (_) => const OrdersScreen(search: true),
  'RecordSearch': (_) => const RecordsScreen(search: true),
  'MedDetail': (_) => const MedDetailScreen(),
  'RxCart': (_) => const RxCartScreen(),
  'RxUpload': (_) => const RxUploadScreen(),
  'RxCamera': (_) => const RxCameraScreen(),
  'RxReview': (_) => const RxReviewScreen(),
  'RxVerify': (_) => const RxVerifyScreen(),
  'RxPaying': (_) => const RxPayingScreen(),
  'RxPlaced': (_) => const RxPlacedScreen(),
  'RxTrack': (_) => const RxTrackScreen(),
  'RxOnTheWay': (_) => const RxTrackScreen(riding: true),
  'RxDelivered': (_) => const RxDeliveredScreen(),
  'RxBlurry': (_) => const RxBlurryScreen(),
  'RxRejected': (_) => const RxRejectedScreen(),
  'PaymentFailed': (_) => const PaymentFailedScreen(),
  'RxViewer': (_) => const RxViewerScreen(),
  'RecordViewer': (_) => const RecordViewerScreen(),
  'AddRecord': (_) => const AddRecordScreen(),
  'OrderDetail': (_) => const OrderDetailScreen(),
  'Invoice': (_) => const InvoiceScreen(),
  'Wallet': (_) => const WalletScreen(),
  'WalletAdd': (_) => const WalletAddScreen(),
  'Payments': (_) => const PaymentsScreen(),
  'Referral': (_) => const ReferralScreen(),
  'Notifications': (_) => const NotificationsScreen(),
  'NotifSettings': (_) => const NotifSettingsScreen(),
  'Language': (_) => const LanguageScreen(),
  'Privacy': (_) => const PrivacyScreen(),
  'Help': (_) => const HelpScreen(),
  'Pharmacy': (_) => const PharmacyScreen(),
  'Consults': (_) => const ConsultsScreen(),
  'RxQuote': (_) => const RxQuoteScreen(),
  'Addresses': (_) => const AddressesScreen(),
  'Cabinet': (_) => const CabinetScreen(),
  'CompareReports': (_) => const CompareReportsScreen(),
  'VisitPrep': (_) => const VisitPrepScreen(),
  'EditProfile': (_) => const EditProfileScreen(),
  'Profile': (_) => const ProfileScreen(),
  'AddMember': (_) => const AddMemberScreen(),
  'EditMember': (_) => const EditMemberScreen(),
  'MemberProfile': (_) => const MemberProfileScreen(),
  'Family': (_) => const FamilyScreen(),
  'Permissions': (_) => const PermissionsScreen(),
  'OnboardPermissions': (_) => const PermissionsScreen(onboarding: true),
  'OnboardFamily': (_) => const FamilyScreen(onboarding: true),
  'OnboardDone': (_) => const AnimSuccessScreen(autoHome: true),
  'Setup': (_) => const SetupScreen(),
  'ABHA': (_) => const AbhaScreen(),
  'EmergencyCard': (_) => const EmergencyCardScreen(),
  'DoseTracker': (_) => const DoseTrackerScreen(),
  'MissedDose': (_) => const MissedDoseScreen(),
  'Refill': (_) => const RefillScreen(),
  'LockNotif': (_) => const LockNotifScreen(),
  'DocHome': (_) => const DocHomeScreen(),
  'DocList': (_) => const DocListScreen(),
  'DocProfile': (_) => const DocProfileScreen(),
  'DocBooked': (_) => const DocBookedScreen(),
  'DocCall': (_) => const DocCallScreen(),
  'DocSummary': (_) => const DocSummaryScreen(),
  'LabHome': (_) => const LabHomeScreen(),
  'LabTest': (_) => const LabTestScreen(),
  'LabBooked': (_) => const LabBookedScreen(),
  'OrdersEmpty': (_) => const OrdersEmptyScreen(),
  'RecordsEmpty': (_) => const RecordsEmptyScreen(),
  'ErrorState': (_) => const ErrorStateScreen(),
  'Offline': (_) => const OfflineScreen(),
  'MoreServices': (_) => const MoreServicesScreen(),
  'Analysing': (_) => const AnalysingScreen(),
  'Analysis': (_) => const AnalysisScreen(),
  'AnimSuccess': (_) => const AnimSuccessScreen(),
  'AccountDetails': (_) => const AccountDetailsScreen(),
  'AnimLogin': (_) => const LoginScreen(),
  'OrdersLoading': (_) => const OrdersScreen(),
  'HomeLoading': (_) => const HomeScreen(),
};

/// Tab roots (shown inside the shell, never pushed).
const Map<String, String> nativeTabs = {
  'Home': '/home',
  'Orders': '/orders',
  'FamilyHub': '/family',
  'Records': '/records',
};
