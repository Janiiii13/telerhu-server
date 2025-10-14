import 'package:flutter/material.dart';
import 'realchat.dart';

class RealDoctorChat extends StatefulWidget {
  final String username;

  const RealDoctorChat({super.key, required this.username});

  @override
  State<RealDoctorChat> createState() => _RealDoctorChatState();
}

class _RealDoctorChatState extends State<RealDoctorChat> {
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

  @override
  void dispose() {
    _lastNameController.dispose();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _ageController.dispose();
    _symptomsController.dispose();
    _otherSymptomController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: Text('Real Doctor Chat'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: _formSubmitted && _fillingNewForm,
        leading:
            _formSubmitted && _fillingNewForm
                ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() {
                      _fillingNewForm = false;
                    });
                  },
                )
                : null,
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
                  : buildDoctorList(),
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

  Widget buildDoctorList() {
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
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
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
                title: Text(
                  doctor['name']!,
                  style: TextStyle(color: primaryGreen),
                ),
                subtitle: Text(doctor['specialty']!),
                trailing: ElevatedButton(
                  onPressed: () {
                    // Build patient info as the first chat message
                    String patientInfo = """
Patient Info:
Name: ${_lastNameController.text}, ${_firstNameController.text} ${_middleNameController.text}
Age: ${_ageController.text}
Sex: ${_selectedSex ?? ''}
Address: ${_addressController.text}
Symptoms: ${_symptomsController.text}
""";

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => RealChatPage(
                              sender: widget.username,
                              doctor: doctor['name']!,
                              initialMessage: patientInfo,
                            ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Chat'),
                ),
              ),
            );
          },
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
}
