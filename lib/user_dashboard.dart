import 'package:flutter/material.dart';
import 'package:telerhu_app/inbox_page.dart';
import 'video_call_page.dart';
import 'chats.dart';

class UserDashboard extends StatefulWidget {
  final String username;

  const UserDashboard({super.key, required this.username});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _middleNameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _symptomsController = TextEditingController();
  final TextEditingController _otherSymptomController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  bool _formSubmitted = false;
  bool _fillingNewForm = false;
  String? _selectedSex;

  final List<String> _symptomOptions = [
    'Fever',
    'Cough',
    'Headache',
    'Fatigue',
    'Nausea',
    'Other',
  ];
  final List<String> _selectedSymptoms = [];
  bool _showOtherSymptomField = false;

  late TabController _tabController;

  final List<Map<String, String>> _doctors = [
    {
      'name': 'Dr. Maria Cruz',
      'specialty': 'General Physician',
      'contact': 'maria.cruz@rhu.ph',
    },
    {
      'name': 'Dr. Juan Dela Vega',
      'specialty': 'Pediatrician',
      'contact': 'juan.delavega@rhu.ph',
    },
    {
      'name': 'Dr. Ana Santos',
      'specialty': 'OB-GYN',
      'contact': 'ana.santos@rhu.ph',
    },
  ];

  bool hasNotifications = true;
  final List<String> notifications = [
    'Your video consultation request was approved.',
    'You have a new message from Dr. Maria Cruz.',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _lastNameController.dispose();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _ageController.dispose();
    _symptomsController.dispose();
    _otherSymptomController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _showNotifications() {
    setState(() {
      hasNotifications = false;
    });

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Notifications'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: const Icon(Icons.notifications),
                    title: Text(notifications[index]),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                child: const Text('Close'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showBackButton = _formSubmitted && _fillingNewForm;
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: Text('Welcome, ${widget.username}'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: showBackButton,
        leading:
            showBackButton
                ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() {
                      _fillingNewForm = false;
                    });
                  },
                )
                : null,
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications),
                tooltip: 'Notifications',
                onPressed: _showNotifications,
              ),
              if (hasNotifications)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.mail_outline),
            tooltip: 'Inbox',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InboxPage()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              showDialog(
                context: context,
                builder:
                    (context) => AlertDialog(
                      title: const Text("Confirm Logout"),
                      content: const Text("Are you sure you want to logout?"),
                      actions: [
                        TextButton(
                          child: const Text("Cancel"),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        TextButton(
                          child: const Text("Logout"),
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/',
                              (route) => false,
                            );
                          },
                        ),
                      ],
                    ),
              );
            },
          ),
        ],
      ),
      backgroundColor: const Color(0xFFB2D8B2),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 15,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child:
              !_formSubmitted || _fillingNewForm
                  ? buildForm()
                  : buildDoctorTabs(),
        ),
      ),
    );
  }

  Widget buildForm() {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fill the Form',
            style: TextStyle(
              fontSize: 24,
              color: primaryGreen,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          buildTextField('Last Name', _lastNameController, Icons.person),
          const SizedBox(height: 15),
          buildTextField(
            'First Name',
            _firstNameController,
            Icons.person_outline,
          ),
          const SizedBox(height: 15),
          buildTextField('Middle Name', _middleNameController, Icons.person_2),
          const SizedBox(height: 15),
          buildTextField('Age', _ageController, Icons.cake, isNumber: true),
          const SizedBox(height: 15),
          buildDropdownField(),
          const SizedBox(height: 15),

          /// SYMPTOMS SECTION
          Text(
            'Symptoms / Concerns',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: primaryGreen,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (context) {
                  return StatefulBuilder(
                    builder: (context, setModalState) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: ListView(
                          shrinkWrap: true,
                          children:
                              _symptomOptions.map((symptom) {
                                return CheckboxListTile(
                                  title: Text(symptom),
                                  value: _selectedSymptoms.contains(symptom),
                                  onChanged: (bool? selected) {
                                    setModalState(() {
                                      setState(() {
                                        if (selected == true) {
                                          if (!_selectedSymptoms.contains(
                                            symptom,
                                          )) {
                                            _selectedSymptoms.add(symptom);
                                          }
                                          if (symptom == 'Other') {
                                            _showOtherSymptomField = true;
                                          }
                                        } else {
                                          _selectedSymptoms.remove(symptom);
                                          if (symptom == 'Other') {
                                            _showOtherSymptomField = false;
                                            _otherSymptomController.clear();
                                          }
                                        }
                                      });
                                    });
                                  },
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  activeColor: primaryGreen,
                                );
                              }).toList(),
                        ),
                      );
                    },
                  );
                },
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _selectedSymptoms.isEmpty
                    ? 'Tap to select symptoms'
                    : _selectedSymptoms.join(', '),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_showOtherSymptomField)
            buildTextField(
              'Please specify other symptoms',
              _otherSymptomController,
              Icons.info,
            ),
          const SizedBox(height: 15),
          buildTextField('Address', _addressController, Icons.home),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                if (_formKey.currentState!.validate() && _selectedSex != null) {
                  final allSymptoms = List<String>.from(_selectedSymptoms);
                  if (_showOtherSymptomField &&
                      _otherSymptomController.text.isNotEmpty) {
                    allSymptoms.add("Other: ${_otherSymptomController.text}");
                  }
                  _symptomsController.text = allSymptoms.join(', ');

                  setState(() {
                    _formSubmitted = true;
                    _fillingNewForm = false;
                  });
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 5,
              ),
              child: const Text(
                'Submit',
                style: TextStyle(fontSize: 20, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildTextField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool isNumber = false,
    bool isMultiline = false,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2F8D46)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F8D46), width: 2),
        ),
      ),
      maxLines: isMultiline ? 3 : 1,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter your $label';
        }
        if (isNumber && int.tryParse(value) == null) {
          return 'Please enter a valid number';
        }
        return null;
      },
    );
  }

  Widget buildDropdownField() {
    return DropdownButtonFormField<String>(
      value: _selectedSex,
      decoration: InputDecoration(
        labelText: 'Sex',
        prefixIcon: const Icon(Icons.wc, color: Color(0xFF2F8D46)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items:
          ['Male', 'Female', 'Other']
              .map((sex) => DropdownMenuItem(value: sex, child: Text(sex)))
              .toList(),
      onChanged: (value) => setState(() => _selectedSex = value),
      validator: (value) => value == null ? 'Please select your sex' : null,
    );
  }

  Widget buildDoctorTabs() {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Available Doctors to Contact',
          style: TextStyle(
            fontSize: 24,
            color: primaryGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),
        TabBar(
          controller: _tabController,
          labelColor: primaryGreen,
          indicatorColor: primaryGreen,
          tabs: const [Tab(text: 'Chat'), Tab(text: 'Video Call')],
        ),
        SizedBox(
          height: 300,
          child: TabBarView(
            controller: _tabController,
            children: [
              buildDoctorList(isChat: true),
              buildDoctorList(isChat: false),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: ElevatedButton(
            onPressed: () => setState(() => _fillingNewForm = true),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 5,
            ),
            child: const Text(
              'Fill Another Form',
              style: TextStyle(fontSize: 18, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget buildDoctorList({required bool isChat}) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return ListView.builder(
      itemCount: _doctors.length,
      itemBuilder: (context, index) {
        final doctor = _doctors[index];
        return Card(
          elevation: 3,
          margin: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: primaryGreen,
              child: const Icon(Icons.person, color: Colors.white),
            ),
            title: Text(doctor['name']!, style: TextStyle(color: primaryGreen)),
            subtitle: Text(doctor['specialty']!),
            trailing: ElevatedButton(
              onPressed: () {
                if (isChat) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => ChatPage(
                            sender: widget.username,
                            doctor: doctor['name']!,
                            initialMessage: '',
                          ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => VideoCallPage(
                            name:
                                "${_lastNameController.text}, ${_firstNameController.text} ${_middleNameController.text}",
                            age: _ageController.text,
                            sex: _selectedSex ?? '',
                            symptoms: _symptomsController.text,
                            address: _addressController.text,
                          ),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              child: Text(isChat ? 'Chat' : 'Video Call'),
            ),
          ),
        );
      },
    );
  }
}
