import path from 'node:path';
import dotenv from 'dotenv';
import { ModuleType, Prisma, PrismaClient } from '@prisma/client';

dotenv.config({ path: path.resolve(__dirname, '..', '.env') });
dotenv.config();

const prisma = new PrismaClient();

/**
 * Zone keys used for the researched Djibouti City listings.
 *
 * Every researched business is really in Djibouti-ville. We also tag the live
 * Ali Sabieh zone so the listings are visible in the app today (the app only
 * accepts devices located in an active zone, and Ali Sabieh is the active one).
 */
const ZONES = ['djibouti_ville', 'ali_sabieh'];
const ALI_SABIEH_ONLY = ['ali_sabieh'];

type DoctorInput = Prisma.DoctorUncheckedCreateInput;
type ProInput = Prisma.HomeServiceProviderUncheckedCreateInput;
type LaundryInput = Prisma.LaundryServiceUncheckedCreateInput;
type ProductInput = Prisma.ProductUncheckedCreateInput;

const doctor = (input: DoctorInput): DoctorInput => ({
  rating: 0,
  reviewCount: 0,
  isAvailable: true,
  isSignedUp: false,
  providerType: 'DOCTOR',
  careModesJson: ['Clinic Visit'],
  languagesJson: ['French', 'Arabic'],
  cityZone: ZONES,
  ...input,
});

// ─────────────────────────────────────────────────────────────────────────────
// DOCTORS / CLINICS / HOSPITALS / SPECIALISTS
// Sources: medyc.io (clinics, hospitals, specialists, dentist & paediatric
// guides, checked Sep 2026), hopital-alshifa.dj/specialties,
// alrahmadj.com, cliniquedentaire.dj, cabinetpediatrieacina.com,
// somclinique.com, cliniqueleheron.com, cliniqueaden.com,
// dj.diplomatie.gouv.fr (French Embassy practitioner list),
// djiboutiyp.com and Google Maps listings (Nov 2026).
// ─────────────────────────────────────────────────────────────────────────────

const alShifaHours = {
  sunday: '08:00 AM - 09:00 PM',
  monday: '08:00 AM - 09:00 PM',
  tuesday: '08:00 AM - 09:00 PM',
  wednesday: '08:00 AM - 09:00 PM',
  thursday: '08:00 AM - 06:00 PM',
  friday: 'Closed',
  saturday: '02:00 PM - 06:30 PM',
};

const alShifaDoctor = (
  id: string,
  name: string,
  specialty: string,
  services: string[],
  about: string,
): DoctorInput =>
  doctor({
    id,
    name,
    specialty,
    providerType: 'DOCTOR',
    experience: 'Specialist at Hôpital Al Shifa, Djibouti',
    consultationFee: 8000,
    about,
    location: 'Hôpital Al Shifa, Route de Venise, Djibouti Ville',
    contactPhone: '+25321328500',
    contactWhatsApp: '+25377575509',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: services,
    workingHoursJson: alShifaHours,
  });

const alRahmaHours = {
  saturday: '08:00 AM - 12:30 PM, 04:00 PM - 07:30 PM',
  sunday: '08:00 AM - 12:30 PM, 04:00 PM - 07:30 PM',
  monday: '08:00 AM - 12:30 PM, 04:00 PM - 07:30 PM',
  tuesday: '08:00 AM - 12:30 PM, 04:00 PM - 07:30 PM',
  wednesday: '08:00 AM - 12:30 PM, 04:00 PM - 07:30 PM',
  thursday: '08:00 AM - 12:30 PM',
  friday: 'Closed (24/7 emergency only)',
};

const alRahmaDoctor = (
  id: string,
  name: string,
  specialty: string,
  services: string[],
  about: string,
): DoctorInput =>
  doctor({
    id,
    name,
    specialty,
    experience: 'Specialist at Hôpital Al-Rahma, Djibouti',
    consultationFee: 5000,
    about,
    location: 'Hôpital Al-Rahma, Hodan, Balbala, Djibouti',
    contactPhone: '+25321364113',
    languagesJson: ['Arabic', 'French'],
    servicesJson: services,
    workingHoursJson: alRahmaHours,
  });

const doctors: DoctorInput[] = [
  // ── Existing rows refreshed with verified data ───────────────────────────
  doctor({
    id: 'd1',
    name: 'SOM Clinique et Centre de Diagnostic',
    specialty: 'Multi-Specialty Clinic & Diagnostics',
    providerType: 'CLINIC',
    rating: 4.5,
    reviewCount: 14,
    experience: 'Private clinic and diagnostic centre',
    consultationFee: 5000,
    about:
      'Private clinic and diagnostic centre on Rue d’Athènes in central Djibouti, open 07:00–23:00 daily. Specialist consultations, CT scan, X-ray, ultrasound, ECG, laboratory and pharmacy. Health check-up package advertised at 18,000 DJF for 12 tests. Official site: somclinique.com.',
    location: 'Rue d’Athènes, centre-ville, BP 2537, Djibouti',
    contactPhone: '+25321335015',
    contactWhatsApp: '+25377731515',
    languagesJson: ['French', 'Arabic', 'Somali', 'English'],
    servicesJson: [
      'Specialist consultations',
      'CT scan',
      'X-ray',
      'Ultrasound',
      'ECG',
      'Laboratory',
      'Pharmacy',
      'Health check-up',
    ],
    workingHoursJson: {
      weekdays: '07:00 AM - 11:00 PM',
      saturday: '07:00 AM - 11:00 PM',
      sunday: '07:00 AM - 11:00 PM',
    },
  }),
  doctor({
    id: 'd2',
    name: 'Cabinet Pédiatrie Acina',
    specialty: 'Pediatrics & Vaccination',
    providerType: 'DOCTOR',
    rating: 4.6,
    reviewCount: 8,
    experience: 'Pediatric practice and vaccination centre',
    consultationFee: 5000,
    about:
      'Pediatric practice in Quartier de l’Aviation led by Dr Emma Acina, with Dr Malika Moussa (pediatrician) and general practitioners Dr Fatouma Yacin Ali and Dr Saada. Vaccination centre and child development assessments. Hours: Saturday–Thursday 08:30–12:30 and 16:30–18:30, Friday closed. Official site: cabinetpediatrieacina.com.',
    location:
      'Quartier de l’Aviation (street between superette La 5 and restaurant Cultures), Djibouti',
    contactPhone: '+25321357575',
    languagesJson: ['French', 'Arabic', 'Somali', 'English'],
    servicesJson: [
      'Child consultation',
      'Pediatric follow-up',
      'Growth monitoring',
      'Vaccination',
      'Learning & development assessment',
      'General medicine',
    ],
    workingHoursJson: {
      saturday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      sunday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      monday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      tuesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      wednesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      thursday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'd3',
    name: 'Clinique Le Héron',
    specialty: 'Private Clinic – Emergency, Maternity & Surgery',
    providerType: 'CLINIC',
    rating: 4.3,
    reviewCount: 11,
    experience: 'Private clinic with 24/7 emergency care',
    consultationFee: 8000,
    about:
      'Private clinic in Héron next to CRIPEN. Emergency department, ambulance and pharmacy open 24/7; MRI, radiology, gynaecology-obstetrics, urology, paediatrics, cardiology, orthopaedics, dental, imaging and laboratory. Official site: cliniqueleheron.com.',
    location: 'Héron, à côté du CRIPEN, Djibouti',
    contactPhone: '+25321345513',
    contactWhatsApp: '+25377232222',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: [
      '24/7 emergency',
      'Ambulance',
      '24/7 pharmacy',
      'Gynaecology & obstetrics',
      'Urology',
      'Paediatrics',
      'MRI & radiology',
      'Laboratory',
      'Cardiology',
      'Orthopaedics',
      'Dental',
    ],
    workingHoursJson: {
      weekdays: 'Open 24 hours',
      saturday: 'Open 24 hours',
      sunday: 'Open 24 hours',
    },
  }),
  doctor({
    id: 'd4',
    name: 'Clinique Dentaire Dr Nasihe Fathi',
    specialty: 'Dentistry & Orthodontics',
    providerType: 'DOCTOR',
    rating: 4.7,
    reviewCount: 16,
    experience: 'Dental and orthodontic practice',
    consultationFee: 6000,
    about:
      'Dental practice on Rue d’Éthiopie listed by the French Embassy in Djibouti for dentistry and orthodontics (Dr Nasihe Fathi). Preventive dental care, tooth repair, orthodontics and routine oral consultations. Confirm hours by phone.',
    location: 'Rue d’Éthiopie, Djibouti',
    contactPhone: '+25321356769',
    languagesJson: ['French', 'Arabic'],
    servicesJson: [
      'Dental consultation',
      'Scaling',
      'Fillings',
      'Orthodontics',
      'Oral care advice',
    ],
    workingHoursJson: {
      weekdays: '09:00 AM - 06:00 PM',
      saturday: '09:00 AM - 01:00 PM',
      sunday: 'Closed',
    },
  }),
  doctor({
    id: 'd5',
    name: 'Djibouti Medical Center',
    specialty: 'General and Diagnostic Care',
    providerType: 'CLINIC',
    rating: 4.4,
    reviewCount: 9,
    experience: 'Medical centre',
    consultationFee: 5000,
    about:
      'Medical centre listed in Djibouti business directories as Djibouti Medical Center, BP 2737, phone +253 21 35 04 62. Outpatient consultations and diagnostics.',
    location: 'Lot 52 53 54, BP 2737, Quartier 7 Sud, Djibouti',
    contactPhone: '+25321350462',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: ['General consultation', 'Diagnostics', 'Checkups'],
    workingHoursJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '08:30 AM - 01:00 PM',
      sunday: 'Closed',
    },
  }),
  doctor({
    id: 'd9',
    name: 'Dr Bruno Dell’Aquila',
    specialty: 'General Medicine & Ophthalmology',
    providerType: 'DOCTOR',
    experience: 'Doctor approved by the French Embassy',
    consultationFee: 5000,
    about:
      'Dr Bruno Dell’Aquila is listed by the French Embassy in Djibouti as an embassy-approved doctor at the Pôle médical, Place Lagarde – Immeuble BDMO (+253 21 35 38 59). Eye consultations are also listed at +253 21 35 27 24, Sunday to Thursday mornings.',
    location: 'Pôle médical, Place Lagarde – Immeuble BDMO, Djibouti',
    contactPhone: '+25321353859',
    contactWhatsApp: '+25321352724',
    languagesJson: ['French', 'English'],
    servicesJson: [
      'General consultation',
      'Eye consultation',
      'Embassy-approved medical visits',
    ],
    workingHoursJson: {
      sunday: '08:00 AM - 12:00 PM',
      monday: '08:00 AM - 12:00 PM',
      tuesday: '08:00 AM - 12:00 PM',
      wednesday: '08:00 AM - 12:00 PM',
      thursday: '08:00 AM - 12:00 PM',
      friday: 'Closed',
      saturday: 'Closed',
    },
  }),
  doctor({
    id: 'd14',
    name: 'Clinique Aden',
    specialty: 'Private Clinic – Maternity, Pediatrics & Surgery',
    providerType: 'CLINIC',
    rating: 4.3,
    reviewCount: 41,
    experience: 'Private maternity clinic with two sites',
    consultationFee: 8000,
    about:
      'Private clinic with a Héron site (general medicine 24/7) and a Siesta site at complexe Damal, route de la Siesta (Saturday–Thursday 09:00–13:00 and 17:00–22:00). Maternity with delivery rooms, neonatology and operating theatres. Official site: cliniqueaden.com.',
    location:
      'Héron site and Siesta site (complexe Damal, route de la Siesta), Djibouti',
    contactPhone: '+25321253232',
    contactWhatsApp: '+25321253333',
    languagesJson: ['French', 'Arabic'],
    servicesJson: [
      'General medicine',
      'Maternity',
      'Paediatrics',
      'Surgery',
      'Gynaecology & obstetrics',
    ],
    workingHoursJson: {
      weekdays:
        'Héron: 24 hours; Siesta: 09:00 AM - 01:00 PM, 05:00 PM - 10:00 PM',
      saturday: 'Héron: 24 hours; Siesta: 09:00 AM - 01:00 PM, 05:00 PM - 10:00 PM',
      sunday: 'Héron: 24 hours; Siesta: Closed',
    },
  }),

  // ── Clinics & hospitals ──────────────────────────────────────────────────
  doctor({
    id: 'dj-doc-clinique-affi',
    name: 'Clinique Affi',
    specialty:
      'Private Clinic – General Medicine, Maternity, Pediatrics & Ophthalmology',
    providerType: 'CLINIC',
    experience: 'Private clinic opened in 2011',
    consultationFee: 6000,
    about:
      'Private clinic on Route des Salines Ouest, opposite the Institut français. General medicine, gynaecology-obstetrics, paediatrics and ophthalmology. Open Sunday–Thursday 08:00–12:00 and 16:00–20:00; paediatrician Saturday–Thursday 16:00–21:00; ophthalmologist Saturday, Sunday and Wednesday.',
    location:
      'Route des Salines Ouest, en face de l’Institut français, Salines Ouest, Djibouti',
    contactPhone: '+25321357474',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: [
      'General medicine',
      'Gynaecology & obstetrics',
      'Paediatrics',
      'Ophthalmology',
      'Physiotherapy',
    ],
    workingHoursJson: {
      sunday: '08:00 AM - 12:00 PM, 04:00 PM - 08:00 PM',
      monday: '08:00 AM - 12:00 PM, 04:00 PM - 08:00 PM',
      tuesday: '08:00 AM - 12:00 PM, 04:00 PM - 08:00 PM',
      wednesday: '08:00 AM - 12:00 PM, 04:00 PM - 08:00 PM',
      thursday: '08:00 AM - 12:00 PM, 04:00 PM - 08:00 PM',
      friday: 'Closed',
      saturday: '08:00 AM - 12:00 PM, 04:00 PM - 08:00 PM',
    },
  }),
  doctor({
    id: 'dj-doc-fk-medical',
    name: 'Clinique FK Medical (SDMS)',
    specialty: 'Private Polyclinic',
    providerType: 'CLINIC',
    experience: 'Private clinic next to the French Embassy',
    consultationFee: 6000,
    about:
      'Private clinic (SDMS) on rue Franchet-d’Espèrey, Plateau du Serpent, next to the French Embassy. Open daily around 07:00–19:00 according to the US Embassy (the clinic describes itself as always open): call before going. Phone +253 21 35 25 85 or mobile +253 77 16 31 71.',
    location:
      'Plateau du Serpent, rue Franchet-d’Espèrey, à côté de l’ambassade de France, Djibouti',
    contactPhone: '+25321352585',
    contactWhatsApp: '+25377163171',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: [
      'General consultation',
      'Specialist consultations',
      'Diagnostics',
      'Checkups',
    ],
    workingHoursJson: {
      weekdays: '07:00 AM - 07:00 PM',
      saturday: '07:00 AM - 07:00 PM',
      sunday: '07:00 AM - 07:00 PM',
    },
  }),
  doctor({
    id: 'dj-doc-cnss-pole-soins',
    name: 'Pôle de soins spécialisés Dr Osman Abdi Ismaël (CNSS)',
    specialty: 'Specialist Care Centre (CNSS)',
    providerType: 'CLINIC',
    experience: 'CNSS specialist care centre',
    consultationFee: 3000,
    about:
      'CNSS centre for insured members (biometric CNSS card required): Centre de soins 1, boulevard de Gaulle, opposite collège Charles-de-Foucauld. Emergency open 24/7. Consultations Sunday–Thursday 08:00–13:00 and 14:30–17:00. Surgery, imaging, laboratory, dental, ophthalmology, cardiology and orthopaedics. CNSS switchboard: +253 21 35 03 21.',
    location:
      'Centre de soins 1, boulevard de Gaulle, en face du collège Charles-de-Foucauld, Djibouti',
    contactPhone: '+25321331860',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: [
      '24/7 emergency',
      'Specialist consultations',
      'Surgery',
      'Imaging',
      'Laboratory',
      'Dental',
      'Ophthalmology',
      'Cardiology',
      'Orthopaedics',
    ],
    workingHoursJson: {
      sunday: '08:00 AM - 01:00 PM, 02:30 PM - 05:00 PM',
      monday: '08:00 AM - 01:00 PM, 02:30 PM - 05:00 PM',
      tuesday: '08:00 AM - 01:00 PM, 02:30 PM - 05:00 PM',
      wednesday: '08:00 AM - 01:00 PM, 02:30 PM - 05:00 PM',
      thursday: '08:00 AM - 01:00 PM, 02:30 PM - 05:00 PM',
      friday: 'Emergency only',
      saturday: 'Emergency only',
    },
  }),
  doctor({
    id: 'dj-doc-peltier',
    name: 'Hôpital Général Peltier (CHU)',
    specialty: 'Public University Hospital',
    providerType: 'CLINIC',
    experience: 'Reference hospital of the CHU de Djibouti',
    consultationFee: 3000,
    about:
      'Reference public hospital of the CHU de Djibouti on Plateau du Serpent: 327 beds, MRI and CT, haemodialysis, 24/7 emergency, paediatrics, surgery, imaging, laboratory, cardiology, burns unit and mental health. Switchboard +253 21 35 07 50; emergencies +253 21 35 09 62; reception +253 21 35 27 12. Public consultation tariff reference: 3,000 DJF.',
    location: 'Le Plateau du Serpent, Djibouti-ville',
    contactPhone: '+25321350750',
    languagesJson: ['French', 'Arabic', 'Somali', 'English'],
    servicesJson: [
      '24/7 emergency',
      'Paediatrics',
      'Surgery',
      'Imaging (MRI, CT)',
      'Laboratory',
      'Dialysis',
      'Cardiology',
      'Burns unit',
      'Mental health',
      'Stomatology',
      'Ophthalmology',
    ],
    workingHoursJson: {
      weekdays: 'Open 24 hours',
      saturday: 'Open 24 hours',
      sunday: 'Open 24 hours',
    },
  }),
  doctor({
    id: 'dj-doc-cheiko',
    name: 'Hôpital Cheiko (CHU, ex-hôpital de Balbala)',
    specialty: 'Public University Hospital',
    providerType: 'CLINIC',
    experience: 'CHU hospital in Balbala',
    consultationFee: 3000,
    about:
      'Former Balbala hospital, part of the CHU de Djibouti since 2023: 207 beds, 24/7 emergency, maternity, paediatrics, surgery, imaging, laboratory, orthopaedics, oncology, cardiology, ophthalmology and stomatology. Reception +253 21 36 08 38 or +253 21 36 05 33. CHU switchboard +253 21 35 07 50.',
    location: 'Balbala, Djibouti',
    contactPhone: '+25321360838',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: [
      '24/7 emergency',
      'Maternity',
      'Paediatrics',
      'Surgery',
      'Imaging',
      'Laboratory',
      'Orthopaedics',
      'Oncology',
      'Cardiology',
      'Ophthalmology',
      'Stomatology',
    ],
    workingHoursJson: {
      weekdays: 'Open 24 hours',
      saturday: 'Open 24 hours',
      sunday: 'Open 24 hours',
    },
  }),
  doctor({
    id: 'dj-doc-dar-el-hanan',
    name: 'Maternité Dar El Hanan (CHU)',
    specialty: 'Public Maternity Hospital',
    providerType: 'CLINIC',
    experience: 'Public maternity hospital of the CHU',
    consultationFee: 3000,
    about:
      'Public maternity hospital of the CHU de Djibouti in commune de Boulaos: 141 beds, gynaecology-obstetrics and neonatology, obstetric emergency unit, open 24/7. Reception +253 21 35 17 38; CHU switchboard +253 21 35 07 50.',
    location: 'Commune de Boulaos, Djibouti-ville',
    contactPhone: '+25321351738',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: [
      '24/7 obstetric emergency',
      'Maternity',
      'Gynaecology & obstetrics',
      'Neonatology',
    ],
    workingHoursJson: {
      weekdays: 'Open 24 hours',
      saturday: 'Open 24 hours',
      sunday: 'Open 24 hours',
    },
  }),
  doctor({
    id: 'dj-doc-al-shifa',
    name: 'Hôpital Al Shifa',
    specialty: 'Private Hospital – 15 Clinical Specialties',
    providerType: 'CLINIC',
    experience: 'Private hospital on Route de Venise',
    consultationFee: 6000,
    about:
      'Private hospital on Route de Venise with 15 clinical specialties: general medicine, internal medicine, paediatrics, gynaecology, cardiology, pulmonology, gastroenterology, infectious diseases, endocrinology, dermatology, radiology and imaging (CT, MRI, mammography), pathology and ENT. Hours: Sunday–Wednesday 08:00–21:00, Thursday 08:00–18:00, Saturday 14:00–18:30, Friday closed. Official site: hopital-alshifa.dj.',
    location: 'Route de Venise, Djibouti Ville',
    contactPhone: '+25321328500',
    contactWhatsApp: '+25377575509',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: [
      'General medicine',
      'Internal medicine',
      'Paediatrics',
      'Gynaecology',
      'Cardiology',
      'Pulmonology',
      'Gastroenterology',
      'Infectious diseases',
      'Endocrinology',
      'Dermatology',
      'Radiology & imaging (CT, MRI, mammography)',
      'ENT (ORL)',
      'Laboratory',
    ],
    workingHoursJson: {
      sunday: '08:00 AM - 09:00 PM',
      monday: '08:00 AM - 09:00 PM',
      tuesday: '08:00 AM - 09:00 PM',
      wednesday: '08:00 AM - 09:00 PM',
      thursday: '08:00 AM - 06:00 PM',
      friday: 'Closed',
      saturday: '02:00 PM - 06:30 PM',
    },
  }),
  doctor({
    id: 'dj-doc-al-rahma',
    name: 'Hôpital Al-Rahma',
    specialty: 'Private Hospital – Surgery, Maternity & Emergency',
    providerType: 'CLINIC',
    experience: 'Private hospital founded in 2008',
    consultationFee: 5000,
    about:
      'Private hospital in Hodan, Balbala (Hayableh), founded in 2008. Emergency, imaging, laboratory and pharmacy open 24/7; intensive care, neonatology, surgery, ophthalmology, cardiology with catheterisation lab, neurology and dentist clinics. Clinics Saturday–Wednesday 08:00–12:30 and 16:00–19:30, Thursday 08:00–12:30. Official site: alrahmadj.com.',
    location: 'Hodan, Balbala (Hayableh), Djibouti',
    contactPhone: '+25321364113',
    languagesJson: ['Arabic', 'French', 'English'],
    servicesJson: [
      '24/7 emergency',
      'Imaging & radiology',
      'Laboratory',
      'Pharmacy',
      'Intensive care',
      'Neonatology',
      'Surgery',
      'Orthopaedics',
      'Ophthalmology',
      'Cardiology & catheterisation',
      'Neurology',
      'Dental clinic',
    ],
    workingHoursJson: alRahmaHours,
  }),

  // ── Individual doctors at Al Shifa ───────────────────────────────────────
  alShifaDoctor(
    'dj-doc-shifa-monia-bahri',
    'Dr Monia Bahri Kouki',
    'Family Medicine',
    ['Family medicine', 'Chronic disease follow-up', 'Vaccination', 'Health check-ups'],
    'Family doctor (médecin de famille) at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-abderrahim-naoui',
    'Dr Abderrahim Naoui',
    'Internal Medicine',
    ['Internal medicine', 'Chronic disease care', 'Complex diagnosis'],
    'Internal medicine specialist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-ahmed-guiga',
    'Dr Ahmed Guiga',
    'Internal Medicine',
    ['Internal medicine', 'Chronic disease care', 'Post-hospital follow-up'],
    'Associate professor of internal medicine at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-abdoulkader-saleh',
    'Dr Abdoulkader Saleh Ali',
    'Pediatrics – Pediatric Cardiology',
    ['Child consultation', 'Pediatric cardiology', 'Childhood vaccination', 'Growth follow-up'],
    'Pediatrician and pediatric cardiologist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-ahmed-smida',
    'Dr Ahmed Smida',
    'Gynaecology-Obstetrics',
    ['Gynaecology consultation', 'Pregnancy follow-up', 'Ultrasound', 'Contraception'],
    'Associate professor of gynaecology-obstetrics at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-fadoum-bouh',
    'Dr Fadoum Hassan Bouh',
    'Cardiology',
    ['Cardiology consultation', 'ECG', 'Hypertension care', 'Heart rhythm care'],
    'Cardiologist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-anissa-abdi',
    'Dr Anissa-Sahan Abdoulkader Abdi',
    'Pulmonology',
    ['Pulmonology consultation', 'Asthma care', 'Sleep apnoea assessment', 'Persistent cough'],
    'Respiratory medicine specialist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-habone-elmi',
    'Dr Habone Hassan Elmi',
    'Infectious Diseases',
    ['Infectious disease consultation', 'Tuberculosis care', 'Travel health advice', 'Hepatitis care'],
    'Infectious disease specialist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-fayez-badawi',
    'Dr Fayez Badawi',
    'Dermatology-Venereology',
    ['Dermatology consultation', 'Acne & eczema care', 'Skin allergy care', 'Hair & nail care'],
    'Dermatology-venereology specialist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-sami-kouki',
    'Pr Sami Kouki',
    'Radiology & Medical Imaging',
    ['MRI', 'CT scan', 'Ultrasound', 'Mammography', 'Interventional imaging'],
    'Radiologist (military doctor) at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-farida-guedi',
    'Dr Farida Abdoulkader Guedi',
    'Radiology',
    ['Radiology', 'Ultrasound', 'Mammography', 'CT scan'],
    'Radiologist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-abdourahman-waberi',
    'Dr Abdourahman Waberi Ali',
    'Radiology',
    ['Radiology', 'X-ray', 'Ultrasound', 'CT scan'],
    'Radiologist at Hôpital Al Shifa, Djibouti.',
  ),
  alShifaDoctor(
    'dj-doc-shifa-rami-labib',
    'Dr Rami Labib',
    'ENT (Oto-rhino-laryngology)',
    ['ENT consultation', 'Sinus care', 'Hearing assessment', 'Voice & throat care'],
    'ENT specialist at Hôpital Al Shifa, Djibouti.',
  ),

  // ── Individual doctors at Al-Rahma ───────────────────────────────────────
  alRahmaDoctor(
    'dj-doc-rahma-mohamed-abbas',
    'Dr Mohamed Abbas',
    'Orthopaedic Surgery',
    ['Orthopaedics', 'Joint & bone surgery', 'Fracture care'],
    'Orthopaedic surgeon and hospital director at Hôpital Al-Rahma, Djibouti.',
  ),
  alRahmaDoctor(
    'dj-doc-rahma-ashraf-ayyad',
    'Dr Ashraf Ayyad',
    'Orthopaedic Surgery',
    ['Orthopaedics', 'Traumatology', 'Joint care'],
    'Orthopaedic surgeon at Hôpital Al-Rahma, Djibouti (listed as د. اشرف عياد).',
  ),
  alRahmaDoctor(
    'dj-doc-rahma-salah-moawad',
    'Dr Salah Moawad',
    'Dentistry',
    ['Dental consultation', 'Dental prosthetics', 'Oral care'],
    'Dentist at Hôpital Al-Rahma, Djibouti (listed as د. صلاح معوض).',
  ),
  alRahmaDoctor(
    'dj-doc-rahma-mohamed-fayez',
    'Dr Mohamed Fayez Hamouda',
    'Dentistry',
    ['Dental consultation', 'Oral care', 'Dental treatment'],
    'Dentist at Hôpital Al-Rahma, Djibouti.',
  ),
  alRahmaDoctor(
    'dj-doc-rahma-ibrahim-magdy',
    'Dr Ibrahim Magdy Omar Ibrahim',
    'Internal Medicine',
    ['Internal medicine', 'Chronic disease care', 'Inpatient care'],
    'Internal medicine specialist at Hôpital Al-Rahma, Djibouti.',
  ),
  alRahmaDoctor(
    'dj-doc-rahma-ahmed-bashandy',
    'Dr Ahmed Abu El Magd Bashandy',
    'General Surgery',
    ['General surgery', 'Surgical consultation', 'Post-operative follow-up'],
    'General surgeon at Hôpital Al-Rahma, Djibouti.',
  ),

  // ── Independent doctors & specialists ────────────────────────────────────
  doctor({
    id: 'dj-doc-annie-miandabu',
    name: 'Dr Annie Miandabu Mikobi',
    specialty: 'General Medicine',
    experience: 'General practitioner in Quartier de l’Aviation',
    consultationFee: 5000,
    about:
      'General practitioner listed by the French Embassy in Djibouti, consulting in Quartier de l’Aviation with phone +253 21 35 75 75 and mobile +253 77 85 72 04.',
    location: 'Quartier de l’Aviation (Cabinet Acina), Djibouti',
    contactPhone: '+25321357575',
    contactWhatsApp: '+25377857204',
    languagesJson: ['French', 'Arabic'],
    servicesJson: ['General consultation', 'Routine check-up', 'Family medicine'],
    workingHoursJson: {
      saturday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      sunday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      monday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      tuesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      wednesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      thursday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-fatouma-yacin',
    name: 'Dr Fatouma Yacin Ali',
    specialty: 'General Medicine',
    experience: 'General practitioner in Quartier de l’Aviation',
    consultationFee: 5000,
    about:
      'General practitioner listed by the French Embassy in Djibouti and on the Cabinet Acina team page. Phone +253 21 35 75 75, mobile/WhatsApp +253 77 27 60 18.',
    location: 'Quartier de l’Aviation (Cabinet Acina), Djibouti',
    contactPhone: '+25321357575',
    contactWhatsApp: '+25377276018',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: ['General consultation', 'Routine check-up', 'Family medicine'],
    workingHoursJson: {
      saturday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      sunday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      monday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      tuesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      wednesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      thursday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-saada-mahamoud',
    name: 'Dr Saada Mahamoud',
    specialty: 'Internal Medicine',
    experience: 'Internist, Hôpital Militaire de Djibouti',
    consultationFee: 6000,
    about:
      'General practitioner (Djibouti medical school, 2015) and specialist in internal medicine (Université Cheikh Anta Diop, Dakar, 2020), in practice at Hôpital Militaire de Djibouti since February 2021 and listed by the French Embassy. Phone +253 21 35 75 75, mobile/WhatsApp +253 77 26 65 93.',
    location: 'Quartier de l’Aviation (Cabinet Acina), Djibouti',
    contactPhone: '+25321357575',
    contactWhatsApp: '+25377266593',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: ['Internal medicine', 'Adult consultation', 'Medical follow-up'],
    workingHoursJson: {
      saturday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      sunday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      monday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      tuesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      wednesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      thursday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-emma-acina',
    name: 'Dr Emma Acina',
    specialty: 'Pediatrics',
    experience: 'Pediatrician and founder of Cabinet Acina',
    consultationFee: 6000,
    about:
      'Pediatrician and founder of Cabinet Pédiatrie Acina in Quartier de l’Aviation. Offers classic pediatric care plus learning, verbal, non-verbal and attention assessments from 9 and 24 months, and a child health record. Phone +253 21 35 75 75.',
    location: 'Cabinet Pédiatrie Acina, Quartier de l’Aviation, Djibouti',
    contactPhone: '+25321357575',
    languagesJson: ['French', 'Arabic', 'Somali', 'English'],
    servicesJson: [
      'Pediatric consultation',
      'Child development assessment',
      'Growth follow-up',
      'Learning assessment',
    ],
    workingHoursJson: {
      saturday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      sunday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      monday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      tuesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      wednesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      thursday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-malika-moussa',
    name: 'Dr Malika Moussa',
    specialty: 'Pediatrics',
    experience: 'Pediatrician at Cabinet Acina',
    consultationFee: 6000,
    about:
      'Pediatrician on the Cabinet Pédiatrie Acina team, Quartier de l’Aviation. Direct phone/WhatsApp +253 77 82 38 74.',
    location: 'Cabinet Pédiatrie Acina, Quartier de l’Aviation, Djibouti',
    contactPhone: '+25377823874',
    contactWhatsApp: '+25377823874',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: ['Child consultation', 'Pediatric follow-up', 'Vaccination'],
    workingHoursJson: {
      saturday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      sunday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      monday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      tuesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      wednesday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      thursday: '08:30 AM - 12:30 PM, 04:30 PM - 06:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-rachel-ratsimandresy',
    name: 'Dr Rachel Ratsimandresy',
    specialty: 'Pediatrics & Neonatology',
    experience: 'Pediatrician at Clinique Affi',
    consultationFee: 6000,
    about:
      'Pediatrician at Clinique Affi, Salines Ouest, for pediatrics and neonatology follow-up (listed by Petit Futé). Paediatric consultations at Clinique Affi: Saturday–Thursday 16:00–21:00. Phone +253 21 35 74 74.',
    location: 'Clinique Affi, Route des Salines Ouest, Djibouti',
    contactPhone: '+25321357474',
    languagesJson: ['French', 'Arabic'],
    servicesJson: ['Pediatric consultation', 'Neonatology follow-up', 'Child growth monitoring'],
    workingHoursJson: {
      saturday: '04:00 PM - 09:00 PM',
      sunday: '04:00 PM - 09:00 PM',
      monday: '04:00 PM - 09:00 PM',
      tuesday: '04:00 PM - 09:00 PM',
      wednesday: '04:00 PM - 09:00 PM',
      thursday: '04:00 PM - 09:00 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-issa-bogoreh',
    name: 'Dr Issa Abdi Bogoreh',
    specialty: 'Ophthalmology',
    providerType: 'DOCTOR',
    rating: 4.3,
    reviewCount: 14,
    experience: 'Ophthalmology cabinet at Clinique Pasteur',
    consultationFee: 6000,
    about:
      'Ophthalmology clinic at Clinique Pasteur, Gabode 3 (BP 386), listed by the French Embassy and Google Maps (4.3/5 from 14 reviews). Phone +253 21 35 07 07; Clinique Pasteur landline also listed as +253 21 35 74 74.',
    location: 'Clinique Pasteur, Gabode 3, BP 386, Djibouti',
    contactPhone: '+25321350707',
    languagesJson: ['French', 'Arabic'],
    servicesJson: ['Eye consultation', 'Vision test', 'Cataract care', 'Ophthalmology follow-up'],
  }),
  doctor({
    id: 'dj-doc-ramsis-fathi',
    name: 'Dr Ramsis Fathi',
    specialty: 'Dentistry & Implantology',
    experience: 'Dental surgeon with 29+ years in Djibouti',
    consultationFee: 6000,
    about:
      'Dental surgeon at Clinique Dentaire Al Moulk, Moulk Center 2nd floor, Route de l’aéroport. Graduated from the dental faculty of Strasbourg; 29+ years in Djibouti. General dental care, implants, dental surgery, oral hygiene, periodontology, whitening, braces and wisdom teeth. Hours Saturday–Thursday 07:30–12:30 and 15:30–19:30, Friday closed. Site: cliniquedentaire.dj.',
    location: 'Clinique Dentaire Al Moulk, Moulk Center 2ème étage, Route de l’aéroport, Djibouti',
    contactPhone: '+25321350818',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: [
      'General dental care',
      'Implants',
      'Dental surgery',
      'Whitening',
      'Braces',
      'Periodontology',
      'Wisdom teeth',
    ],
    workingHoursJson: {
      saturday: '07:30 AM - 12:30 PM, 03:30 PM - 07:30 PM',
      sunday: '07:30 AM - 12:30 PM, 03:30 PM - 07:30 PM',
      monday: '07:30 AM - 12:30 PM, 03:30 PM - 07:30 PM',
      tuesday: '07:30 AM - 12:30 PM, 03:30 PM - 07:30 PM',
      wednesday: '07:30 AM - 12:30 PM, 03:30 PM - 07:30 PM',
      thursday: '07:30 AM - 12:30 PM, 03:30 PM - 07:30 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-eirik-pertus',
    name: 'Dr Eirik Pertus',
    specialty: 'Dentistry',
    experience: 'Dentist listed by the French Embassy',
    consultationFee: 6000,
    about:
      'Dentist listed by the French Embassy in Djibouti at Kempinski Hôtel, by appointment Saturday–Thursday. Phone +253 21 35 00 38; email maimed.dental@gmail.com.',
    location: 'Kempinski Hôtel, Djibouti',
    contactPhone: '+25321350038',
    languagesJson: ['French', 'English'],
    servicesJson: ['Dental consultation', 'Dental care', 'Oral care advice'],
    workingHoursJson: {
      weekdays: 'By appointment',
      saturday: 'By appointment',
      sunday: 'By appointment',
    },
  }),
  doctor({
    id: 'dj-doc-philippe-niviere',
    name: 'Dr Philippe Nivière',
    specialty: 'Orthodontics',
    experience: 'Orthodontist at Moulk Center',
    consultationFee: 6000,
    about:
      'Orthodontist at Moulk Center, Route de l’aéroport, listed by the French Embassy in Djibouti. Phone +253 21 35 35 25.',
    location: 'Moulk Center, Route de l’aéroport, Djibouti',
    contactPhone: '+25321353525',
    languagesJson: ['French', 'English'],
    servicesJson: ['Orthodontic consultation', 'Braces', 'Orthodontic follow-up'],
  }),
  doctor({
    id: 'dj-doc-denta-clinic',
    name: 'Denta Clinic (Dr Safwat)',
    specialty: 'Dentistry',
    rating: 4.8,
    reviewCount: 43,
    experience: 'Highly rated dental clinic',
    consultationFee: 6000,
    about:
      'Dental clinic on Saline Nord Lot 75, rated 4.8/5 from 43 reviews on Google Maps. Open Monday–Thursday and Saturday–Sunday 08:30–12:00 and 16:30–20:00, Friday closed. Phone +253 77 47 98 97.',
    location: 'Saline Nord, Lot 75, Djibouti',
    contactPhone: '+25377479897',
    languagesJson: ['French', 'Arabic', 'English'],
    servicesJson: ['Dental consultation', 'Dental care', 'Prosthetics', 'Whitening'],
    workingHoursJson: {
      saturday: '08:30 AM - 12:00 PM, 04:30 PM - 08:00 PM',
      sunday: '08:30 AM - 12:00 PM, 04:30 PM - 08:00 PM',
      monday: '08:30 AM - 12:00 PM, 04:30 PM - 08:00 PM',
      tuesday: '08:30 AM - 12:00 PM, 04:30 PM - 08:00 PM',
      wednesday: '08:30 AM - 12:00 PM, 04:30 PM - 08:00 PM',
      thursday: '08:30 AM - 12:00 PM, 04:30 PM - 08:00 PM',
      friday: 'Closed',
    },
  }),
  doctor({
    id: 'dj-doc-adventist-health',
    name: 'Adventist Health Center (Dr Vincent Dionzon)',
    specialty: 'Dentistry',
    experience: 'Dental care at Adventist Health Center',
    consultationFee: 5000,
    about:
      'Adventist Health Center in Arhiba, dental care with Dr Vincent Dionzon. Hours Sunday–Thursday 07:30–12:30 and 16:00–18:00. Phone +253 21 35 61 69.',
    location: 'Arhiba, Djibouti',
    contactPhone: '+25321356169',
    languagesJson: ['French', 'English'],
    servicesJson: ['Dental consultation', 'Dental care', 'Oral hygiene'],
    workingHoursJson: {
      sunday: '07:30 AM - 12:30 PM, 04:00 PM - 06:00 PM',
      monday: '07:30 AM - 12:30 PM, 04:00 PM - 06:00 PM',
      tuesday: '07:30 AM - 12:30 PM, 04:00 PM - 06:00 PM',
      wednesday: '07:30 AM - 12:30 PM, 04:00 PM - 06:00 PM',
      thursday: '07:30 AM - 12:30 PM, 04:00 PM - 06:00 PM',
      friday: 'Closed',
      saturday: 'Closed',
    },
  }),

  // ── Physiotherapy, speech therapy & psychology ───────────────────────────
  doctor({
    id: 'dj-doc-kinactive',
    name: 'Cabinet Kin’Active',
    specialty: 'Physiotherapy & Osteopathy',
    providerType: 'THERAPIST',
    experience: 'Physiotherapy and osteopathy cabinet',
    consultationFee: 5000,
    about:
      'Physiotherapy, osteopathy and Chinese medicine cabinet at Moulk Center, 1st floor. Team includes physiotherapist Mme Sabrine Benkhouja and Dr Alexandre Dautremont. Phone +253 21 34 21 12; mobile/WhatsApp for Dr Dautremont +253 77 76 83 21.',
    location: 'Moulk Center, 1er étage, Route de l’aéroport, Djibouti',
    contactPhone: '+25321342112',
    contactWhatsApp: '+25377768321',
    languagesJson: ['French', 'Arabic'],
    servicesJson: [
      'Physiotherapy',
      'Osteopathy',
      'Rehabilitation',
      'Chinese medicine',
      'Sports physiotherapy',
    ],
    careModesJson: ['Clinic Visit'],
  }),
  doctor({
    id: 'dj-doc-kine-pro',
    name: 'Cabinet Kiné Pro (M. Hibo Ali Houssein)',
    specialty: 'Physiotherapy',
    providerType: 'THERAPIST',
    experience: 'Physiotherapy cabinet in Gabode 5',
    consultationFee: 5000,
    about:
      'Physiotherapy cabinet in Gabode 5 run by M. Hibo Ali Houssein, listed by the French Embassy in Djibouti. Phone +253 21 34 73 21.',
    location: 'Gabode 5, Djibouti',
    contactPhone: '+25321347321',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: ['Physiotherapy', 'Rehabilitation', 'Post-injury care'],
    careModesJson: ['Clinic Visit'],
  }),
  doctor({
    id: 'dj-doc-moustapha-kaire',
    name: 'M. Moustapha Kaire Chirdon',
    specialty: 'Speech Therapy (Orthophonie)',
    providerType: 'THERAPIST',
    experience: 'Speech therapist at Cabinet Acina',
    consultationFee: 5000,
    about:
      'Speech therapist (orthophoniste/logopédiste) at Cabinet Pédiatrie Acina, Quartier de l’Aviation, listed by the French Embassy. Phone +253 21 35 75 75, mobile/WhatsApp +253 77 62 56 16; email kairechirdon23@gmail.com.',
    location: 'Cabinet Pédiatrie Acina, Quartier de l’Aviation, Djibouti',
    contactPhone: '+25321357575',
    contactWhatsApp: '+25377625616',
    languagesJson: ['French', 'Arabic'],
    servicesJson: ['Speech therapy', 'Language assessment', 'Learning support'],
    careModesJson: ['Clinic Visit'],
  }),
  doctor({
    id: 'dj-doc-awo-youssouf',
    name: 'Mme Awo Youssouf',
    specialty: 'Psychology',
    providerType: 'THERAPIST',
    experience: 'Psychologist in Quartier de l’Aviation',
    consultationFee: 5000,
    about:
      'Psychologist in Quartier de l’Aviation, listed by the French Embassy in Djibouti. Phone +253 21 35 75 75, mobile/WhatsApp +253 77 57 52 79.',
    location: 'Quartier de l’Aviation, Djibouti',
    contactPhone: '+25321357575',
    contactWhatsApp: '+25377575279',
    languagesJson: ['French', 'Arabic', 'Somali'],
    servicesJson: ['Psychological support', 'Counselling', 'Therapy'],
    careModesJson: ['Clinic Visit'],
  }),
  doctor({
    id: 'dj-doc-laurence-fimbel',
    name: 'Mme Laurence Fimbel',
    specialty: 'Psychology',
    providerType: 'THERAPIST',
    experience: 'Psychologist in Héron',
    consultationFee: 5000,
    about:
      'Psychologist in Quartier du Héron, listed by the French Embassy in Djibouti. Phone/WhatsApp +253 77 46 40 90.',
    location: 'Quartier du Héron, Djibouti',
    contactPhone: '+25377464090',
    contactWhatsApp: '+25377464090',
    languagesJson: ['French', 'English'],
    servicesJson: ['Psychological support', 'Counselling', 'Therapy'],
    careModesJson: ['Clinic Visit'],
  }),
];

// ─────────────────────────────────────────────────────────────────────────────
// HOME SERVICE PROS (pros)
// Sources: GeoWash/ecowashdj.com, hormangreenclean.com, depanodj.com,
// hara3c.com, infinity-services.fr, karservices.pro, goldentouch.gold,
// Google Maps business listings (Nov 2026), Go Africa Online, Dahaboo,
// Baoobab and Djibouti YP.
// ─────────────────────────────────────────────────────────────────────────────

const djiboutiServiceZone = {
  enabled: true,
  centerLatitude: 11.59444,
  centerLongitude: 43.14806,
  radiusKm: 15,
};

const pro = (input: ProInput): ProInput => ({
  rating: 0,
  reviewCount: 0,
  isAvailable: true,
  isVerified: false,
  responseTime: null,
  imageUrl: null,
  bookingModesJson: ['Home Visit'],
  availabilityJson: {
    weekdays: '08:00 AM - 06:00 PM',
    saturday: '09:00 AM - 02:00 PM',
    sunday: 'Closed',
    serviceZone: djiboutiServiceZone,
  },
  cityZone: ZONES,
  ...input,
});

const pros: ProInput[] = [
  // Refresh existing matched rows
  pro({
    id: 'hsp-1',
    categoryId: 'hs-cleaning',
    name: 'Xtreme Hygiene Solutions Ltd',
    title: 'Cleaning and Hygiene Services',
    rating: 4.5,
    reviewCount: 10,
    yearsExperience: 'Commercial cleaning operator',
    startingPrice: 24,
    isVerified: true,
    responseTime: 'Responds in 30 min',
    about:
      'Local hygiene and cleaning company in Djibouti for home and office cleaning requests: deep cleaning, office cleaning and disinfection. Phone +253 77 82 66 66.',
    location: 'La Plaine, Djibouti City',
    contactPhone: '+25377826666',
    servicesJson: ['Deep cleaning', 'Office cleaning', 'Disinfection', 'Post-construction cleaning'],
    highlightsJson: ['Local company', 'Cleaning specialist'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '09:00 AM - 02:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'hsp-2',
    categoryId: 'hs-plumbing',
    name: 'Djibsolar',
    title: 'Plumbing, Solar & HVAC Installer',
    rating: 4.4,
    reviewCount: 9,
    yearsExperience: 'Building systems provider',
    startingPrice: 28,
    isVerified: true,
    responseTime: 'Responds in 45 min',
    about:
      'Djibsolar on Plateau du Serpent handles plumbing, heat and AC installation and technical building work. Phone +253 21 35 01 47.',
    location: 'Plateau du Serpent, Djibouti City',
    contactPhone: '+25321350147',
    servicesJson: ['Pipe installation', 'Water fittings', 'AC installation', 'Technical inspection'],
    highlightsJson: ['Multi-service firm', 'Technical installations'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '08:30 AM - 05:30 PM',
      saturday: '09:00 AM - 01:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'hsp-4',
    categoryId: 'hs-ac',
    name: 'Polyservices',
    title: 'AC and Cooling Technician',
    rating: 4.3,
    reviewCount: 7,
    yearsExperience: 'Cooling systems company',
    startingPrice: 26,
    isVerified: true,
    responseTime: 'Responds in 40 min',
    about:
      'Djibouti cooling and maintenance company on Quartier 7 for AC service bookings. Phone +253 21 35 52 20.',
    location: 'Quartier 7, Djibouti City',
    contactPhone: '+25321355220',
    servicesJson: ['AC cleaning', 'Cooling repair', 'Maintenance visit', 'Gas refill'],
    highlightsJson: ['Cooling specialist', 'Maintenance support'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '08:30 AM - 06:00 PM',
      saturday: '09:00 AM - 01:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'hsp-5',
    categoryId: 'hs-beauty',
    name: 'SAM Beauty and Spa',
    title: 'Beauty and Wellness',
    rating: 4.6,
    reviewCount: 15,
    yearsExperience: 'Established beauty studio',
    startingPrice: 18,
    isVerified: true,
    responseTime: 'Responds in 25 min',
    about:
      'Beauty and spa business in Héron for at-home grooming and event prep: makeup, hair styling and spa care. Phone +253 77 41 65 48.',
    location: 'Héron, Djibouti City',
    contactPhone: '+25377416548',
    servicesJson: ['Makeup', 'Hair styling', 'Spa care'],
    highlightsJson: ['Beauty studio', 'Event-ready sessions'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '10:00 AM - 08:00 PM',
      saturday: '09:00 AM - 07:00 PM',
      sunday: '10:00 AM - 04:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),
  // Horman Green Clean exists in 3 categories — enrich all three rows
  pro({
    id: 'ad272c88-675c-479a-94ac-427a02c1c41d',
    categoryId: 'hs-ecological-cleaning',
    name: 'Horman Green Clean',
    title: 'Ecological Cleaning & Disinfection',
    startingPrice: 8000,
    isVerified: true,
    responseTime: 'Responds in 2-4 hours',
    about:
      'Eco-friendly cleaning company in Djibouti using certified non-toxic products for homes, offices and vehicles: sofa & furniture cleaning (4-seat sofa set from 10,000 DJF), mattress cleaning, AC cleaning, office cleaning and disinfection. Phone +253 77 61 77 20, WhatsApp +253 77 11 15 56. Site: hormangreenclean.com. Price is indicative; confirm the package.',
    location: 'Djibouti-ville (interventions across the city)',
    contactPhone: '+25377617720',
    servicesJson: [
      'Ecological cleaning',
      'Sofa & furniture cleaning',
      'Mattress cleaning',
      'AC cleaning',
      'Office & business cleaning',
      'Vehicle cleaning',
      'Disinfection',
    ],
    highlightsJson: ['Certified non-toxic products', 'Fast response in 2-4 hours', 'Online booking'],
    bookingModesJson: ['Home Visit', 'Office Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '08:00 AM - 06:00 PM',
      sunday: '08:00 AM - 06:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'df535ba7-4aef-4fcb-adf0-194cc1f616d2',
    categoryId: 'hs-cleaning',
    name: 'Horman Green Clean',
    title: 'Home & Office Cleaning',
    startingPrice: 25000,
    isVerified: true,
    responseTime: 'Responds in 2-4 hours',
    about:
      'Eco-friendly home and office cleaning from Horman Green Clean: living rooms, offices, post-works and regular cleaning with certified non-toxic products. Phone +253 77 61 77 20, WhatsApp +253 77 11 15 56. Site: hormangreenclean.com.',
    location: 'Djibouti-ville (interventions across the city)',
    contactPhone: '+25377617720',
    servicesJson: [
      'Home cleaning',
      'Office cleaning',
      'Post-construction cleaning',
      'Disinfection',
      'Window cleaning',
    ],
    highlightsJson: ['Eco-friendly products', 'Trained technicians', 'Online booking'],
    bookingModesJson: ['Home Visit', 'Office Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '08:00 AM - 06:00 PM',
      sunday: '08:00 AM - 06:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: '59041e5d-dbc4-4850-b9a1-162969fbde6d',
    categoryId: 'hs-ac',
    name: 'Horman Green Clean',
    title: 'AC Cleaning & Maintenance',
    startingPrice: 5000,
    isVerified: true,
    responseTime: 'Responds in 2-4 hours',
    about:
      'Air conditioner cleaning and maintenance in Djibouti by Horman Green Clean: complete cleaning of wall units for healthier air and better performance. Phone +253 77 61 77 20, WhatsApp +253 77 11 15 56. Site: hormangreenclean.com.',
    location: 'Djibouti-ville (interventions across the city)',
    contactPhone: '+25377617720',
    servicesJson: ['AC cleaning', 'AC maintenance', 'Gas check', 'Disinfection'],
    highlightsJson: ['Preventive maintenance included', 'Non-toxic products', 'Online booking'],
    bookingModesJson: ['Home Visit', 'Office Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '08:00 AM - 06:00 PM',
      sunday: '08:00 AM - 06:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),

  // New verified pros
  pro({
    id: 'dj-pro-depano',
    categoryId: 'hs-handyman',
    name: 'Dépano',
    title: 'Home Repair, Cleaning & Handyman Service',
    startingPrice: 3000,
    isVerified: true,
    responseTime: 'Same-day for AC breakdowns',
    about:
      'Dépano is a Djibouti home-repair service with verified artisans for air conditioning, electrical work, plumbing, solar panels and batteries, cleaning and small jobs in Djibouti-ville and Balbala. Open Saturday–Thursday 08:00–20:00. Price confirmed before work, payment after completion, 30-day work guarantee. WhatsApp/call +253 77 36 56 78. Site: depanodj.com. Starting price is indicative; the price is announced before each intervention.',
    location: 'Interventions in Djibouti-ville and Balbala',
    contactPhone: '+25377365678',
    servicesJson: [
      'AC cleaning & repair',
      'AC gas recharge',
      'Electrical troubleshooting',
      'Plumbing & leak repair',
      'Solar panels & batteries',
      'Home & office cleaning',
      'Furniture assembly',
      'Interior painting',
      'Locksmith',
    ],
    highlightsJson: [
      'Price announced before work',
      'Pay after the job is done',
      '30-day work guarantee',
      'WhatsApp booking',
    ],
    bookingModesJson: ['Home Visit', 'WhatsApp Booking'],
    availabilityJson: {
      weekdays: '08:00 AM - 08:00 PM',
      saturday: '08:00 AM - 08:00 PM',
      sunday: '08:00 AM - 08:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-ecowash',
    categoryId: 'hs-ecological-cleaning',
    name: 'Eco Wash',
    title: 'Ecological Cleaning, Disinfection & Vehicle Care',
    rating: 4.9,
    reviewCount: 29,
    yearsExperience: 'Founded in 2021',
    startingPrice: 5000,
    isVerified: true,
    responseTime: 'Free quote by WhatsApp',
    about:
      'Founded in 2021, EcoWash is based at 3852 Rue de Genève, Centre-Ville, and serves Djibouti-ville and surroundings: sofa cleaning by injection-extraction, vehicle cleaning, offices, façades, post-move cleaning, mattresses and AC cleaning, plus Eco Garage (oil change/diagnostics at home) and Eco Move (packing and moving). Open Saturday–Thursday 07:00–12:00 and 15:00–18:00 (Google Maps also lists Sunday–Thursday & Saturday 7:00–17:30, Friday closed). WhatsApp +253 77 76 61 29, landline +253 21 35 29 35. Site: ecowashdj.com. Starting price is indicative; free quote.',
    location: '3852 Rue de Genève, Centre-Ville, Djibouti',
    contactPhone: '+25321352935',
    servicesJson: [
      'Sofa & furniture cleaning',
      'Vehicle cleaning',
      'Office & business cleaning',
      'Façade cleaning',
      'Pre/post-move cleaning',
      'Mattress cleaning',
      'AC cleaning',
      'Disinfection',
      'Packaging & moving (Eco Move)',
      'Oil change & diagnostics at home (Eco Garage)',
    ],
    highlightsJson: [
      '4.9/5 from 29 Google reviews',
      'Eco-friendly products',
      'Free quote',
      'Serves embassies and banks',
    ],
    bookingModesJson: ['Home Visit', 'WhatsApp Quote'],
    availabilityJson: {
      saturday: '07:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      sunday: '07:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      monday: '07:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      tuesday: '07:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      wednesday: '07:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      thursday: '07:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      friday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-hara3c',
    categoryId: 'hs-handyman',
    name: 'HARA 3C',
    title: 'Construction, Renovation & Building Repairs',
    startingPrice: 10000,
    isVerified: true,
    responseTime: 'Fast quote after site visit',
    about:
      'Djiboutian building company (Construction · Consulting · Company) for small, medium and large works: renovation & repair, water networks and manholes, demolition & debris removal, painting & façade rendering, site management and eco-construction. Hours Saturday–Thursday 08:00–13:00 and 16:00–19:00, Friday closed. Phone +253 77 05 75 35; WhatsApp +1 613 286 8297; contact@hara3c.com. Site: hara3c.com. Starting price is indicative; firm quote after site visit.',
    location: 'Rue Nelson Mandela — Bâtiment Mahad, Djibouti',
    contactPhone: '+25377057535',
    servicesJson: [
      'Renovation & repairs',
      'Water networks & manholes',
      'Demolition & debris removal',
      'Painting & façade rendering',
      'Site management',
      'Interior finishing',
      'Eco-construction',
    ],
    highlightsJson: [
      'Seven trades under one roof',
      'No subcontracting',
      'Free online project estimator',
      'Quote after technical visit',
    ],
    bookingModesJson: ['Site Visit', 'WhatsApp Quote'],
    availabilityJson: {
      saturday: '08:00 AM - 01:00 PM, 04:00 PM - 07:00 PM',
      sunday: '08:00 AM - 01:00 PM, 04:00 PM - 07:00 PM',
      monday: '08:00 AM - 01:00 PM, 04:00 PM - 07:00 PM',
      tuesday: '08:00 AM - 01:00 PM, 04:00 PM - 07:00 PM',
      wednesday: '08:00 AM - 01:00 PM, 04:00 PM - 07:00 PM',
      thursday: '08:00 AM - 01:00 PM, 04:00 PM - 07:00 PM',
      friday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-infinity-services',
    categoryId: 'hs-handyman',
    name: 'Infinity Services',
    title: 'Construction, Solar & Technical Services',
    startingPrice: 10000,
    isVerified: true,
    responseTime: 'Responds by phone or WhatsApp',
    about:
      'Djibouti company offering construction & renovation, IT services, security & access control, solar energy and office solutions. Phones/WhatsApp +253 77 83 67 92, +253 77 10 93 56 and +253 77 20 07 07; email infinity.construction.dj@gmail.com. Site: infinity-services.fr. Starting price is indicative; quote on request.',
    location: 'Djibouti',
    contactPhone: '+25377836792',
    servicesJson: [
      'Construction & renovation',
      'Solar energy',
      'Security & access control',
      'IT services',
      'Office solutions',
    ],
    highlightsJson: ['Single partner for multiple trades', 'Solar energy', 'Business solutions'],
    bookingModesJson: ['Site Visit', 'Phone Quote'],
    availabilityJson: {
      weekdays: '08:00 AM - 05:00 PM',
      saturday: '08:00 AM - 01:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-kleentek',
    categoryId: 'hs-cleaning',
    name: 'KleenTek (Kar Services Group)',
    title: 'Cleaning, AC & Home Services',
    startingPrice: 3000,
    isVerified: false,
    responseTime: 'WhatsApp support',
    about:
      'KleenTek, part of Kar Services Group in Djibouti, handles cleaning, AC cleaning and plumbing/home services, alongside Kar Wash (car wash, detailing, AC and vehicle maintenance). Contact Kar Wash/WhatsApp +253 77 87 87 72; KarZone parts +253 77 79 40 40; info@karservices.pro. Site: karservices.pro. Starting price is indicative.',
    location: 'Quartier 6, Djibouti',
    contactPhone: '+25377878772',
    servicesJson: ['AC cleaning', 'Plumbing', 'Home cleaning', 'Home services', 'Vehicle cleaning & detailing'],
    highlightsJson: ['WhatsApp support', 'Car wash & home services group', 'Digital follow-up'],
    bookingModesJson: ['Home Visit', 'WhatsApp Booking'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '08:00 AM - 02:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-djibenergie',
    categoryId: 'hs-electrical',
    name: 'Djib-Énergie',
    title: 'Electrician',
    rating: 5,
    reviewCount: 3,
    startingPrice: 5000,
    isVerified: false,
    responseTime: 'Responds by phone',
    about:
      'Electrician in Quartier 3, Djibouti, rated 5/5 from 3 Google reviews. Hours Monday–Thursday 08:00–18:00, Friday 15:00–20:00, Saturday and Sunday 08:00–18:00. Phone +253 77 28 79 28. Starting price is indicative.',
    location: 'Quartier 3, Djibouti',
    contactPhone: '+25377287928',
    servicesJson: ['Electrical installation', 'Electrical troubleshooting', 'Lighting', 'Meter & panel work'],
    highlightsJson: ['5/5 Google rating', 'Open Friday afternoon', 'Weekend service'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      monday: '08:00 AM - 06:00 PM',
      tuesday: '08:00 AM - 06:00 PM',
      wednesday: '08:00 AM - 06:00 PM',
      thursday: '08:00 AM - 06:00 PM',
      friday: '03:00 PM - 08:00 PM',
      saturday: '08:00 AM - 06:00 PM',
      sunday: '08:00 AM - 06:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-ecosolix',
    categoryId: 'hs-electrical',
    name: 'EcoSolix',
    title: 'Solar & Electrical Installation',
    rating: 5,
    reviewCount: 3,
    startingPrice: 5000,
    isVerified: false,
    responseTime: 'Responds on WhatsApp',
    about:
      'Solar photovoltaic and electrical installation company in Saline Ouest, Djibouti: solar panels, hybrid solar air conditioners and electrical installations. Hours Monday–Thursday 08:00–12:00 and 15:00–18:00, Friday closed, Saturday 09:00–17:00, Sunday 08:00–12:00 and 15:00–18:00. Phone/WhatsApp +253 77 15 66 02. Starting price is indicative.',
    location: 'Saline Ouest, Djibouti',
    contactPhone: '+25377156602',
    servicesJson: ['Solar panels', 'Hybrid solar AC', 'Electrical installation', 'Solar maintenance'],
    highlightsJson: ['5/5 Google rating', 'Solar specialist', 'WhatsApp channel'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      monday: '08:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      tuesday: '08:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      wednesday: '08:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      thursday: '08:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      friday: 'Closed',
      saturday: '09:00 AM - 05:00 PM',
      sunday: '08:00 AM - 12:00 PM, 03:00 PM - 06:00 PM',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-somelec',
    categoryId: 'hs-ac',
    name: 'SOMELEC',
    title: 'Refrigeration & Air Conditioning',
    startingPrice: 5000,
    about:
      'Refrigeration and air-conditioning company on Avenue Nelson Mandela, Djibouti, listed in the Go Africa Online directory. Phone +253 21 34 17 78. Starting price is indicative.',
    location: 'Avenue Nelson Mandela, Djibouti',
    contactPhone: '+25321341778',
    servicesJson: ['AC installation', 'AC maintenance', 'Refrigeration', 'Cold-room repair'],
    highlightsJson: ['Local company', 'Refrigeration specialist'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '09:00 AM - 01:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-proficient-air',
    categoryId: 'hs-ac',
    name: 'Proficient Air',
    title: 'Air Conditioning Specialist',
    startingPrice: 5000,
    about:
      'Air-conditioning company in the Zone Industrielle, BP 89, Djibouti, listed in the Go Africa Online directory. Phone +253 21 35 79 96. Starting price is indicative.',
    location: 'Zone Industrielle, BP 89, Djibouti',
    contactPhone: '+25321357996',
    servicesJson: ['AC installation', 'AC maintenance', 'Cooling repair'],
    highlightsJson: ['Industrial zone base', 'Cooling specialist'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '09:00 AM - 01:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-nouvelle-elite',
    categoryId: 'hs-ac',
    name: 'La Nouvelle Elite',
    title: 'Refrigeration & Air Conditioning',
    startingPrice: 5000,
    about:
      'La Nouvelle Elite, Maskali (Ali Sabieh), installs, maintains and repairs air conditioners and refrigerators. Phone +253 77 07 95 33. Starting price is indicative.',
    location: 'Maskali, Ali Sabieh, Djibouti',
    contactPhone: '+25377079533',
    cityZone: ALI_SABIEH_ONLY,
    servicesJson: ['AC installation', 'AC maintenance', 'Refrigerator repair', 'Cooling repair'],
    highlightsJson: ['Covers Ali Sabieh', 'AC & refrigerator specialist'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '09:00 AM - 01:00 PM',
      sunday: 'Closed',
      serviceZone: {
        enabled: true,
        centerLatitude: 11.15583,
        centerLongitude: 42.7125,
        radiusKm: 15,
      },
    },
  }),
  pro({
    id: 'dj-pro-lemon-med',
    categoryId: 'hs-plumbing',
    name: 'Lemon Med Réparateur',
    title: '24/7 Plumber',
    startingPrice: 3000,
    about:
      'Plumber in Quartier 4, Djibouti, open 24 hours a day, 7 days a week. Phone +253 77 17 17 46. Starting price is indicative.',
    location: 'Quartier 4, Djibouti',
    contactPhone: '+25377171746',
    servicesJson: ['Plumbing repairs', 'Leak repair', 'Pipe unblocking', 'Water fittings'],
    highlightsJson: ['Open 24/7', 'Local plumber'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: 'Open 24 hours',
      saturday: 'Open 24 hours',
      sunday: 'Open 24 hours',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-pro-electricite',
    categoryId: 'hs-electrical',
    name: 'Professionnel Électricité',
    title: '24/7 Electrician',
    startingPrice: 5000,
    about:
      'Electrician in Hayabley, Balbala, open 24 hours except Friday. Phone +253 77 12 27 80. Starting price is indicative.',
    location: 'Hayabley, Balbala, Djibouti',
    contactPhone: '+25377122780',
    servicesJson: ['Electrical installation', 'Electrical repair', 'Fault diagnosis', 'Panel work'],
    highlightsJson: ['24/7 except Friday', 'Balbala service'],
    bookingModesJson: ['Home Visit'],
    availabilityJson: {
      weekdays: 'Open 24 hours',
      friday: 'Closed',
      saturday: 'Open 24 hours',
      sunday: 'Open 24 hours',
      serviceZone: djiboutiServiceZone,
    },
  }),
  pro({
    id: 'dj-pro-golden-touch',
    categoryId: 'hs-handyman',
    name: 'Golden Touch',
    title: 'Renovation, Plumbing, Electrical & Interior Fit-out',
    startingPrice: 10000,
    about:
      'Golden Touch, Zone Industrielle Sud, Djibouti, handles full renovation, interior fit-out & decoration, plumbing, electrical & home automation, painting and cleaning. Phone +253 77 08 92 19; contact@goldentouch.gold. Site: goldentouch.gold. Starting price is indicative; quote on request.',
    location: 'Zone Industrielle Sud, Djibouti',
    contactPhone: '+25377089219',
    servicesJson: [
      'Full renovation',
      'Interior fit-out & decoration',
      'Plumbing',
      'Electrical & home automation',
      'Painting & finishes',
      'Maintenance & cleaning',
    ],
    highlightsJson: ['One team for renovation', 'Flexible budgets', 'Home automation'],
    bookingModesJson: ['Site Visit', 'Phone Quote'],
    availabilityJson: {
      weekdays: '08:00 AM - 06:00 PM',
      saturday: '09:00 AM - 02:00 PM',
      sunday: 'Closed',
      serviceZone: djiboutiServiceZone,
    },
  }),
];

// ─────────────────────────────────────────────────────────────────────────────
// LAUNDRIES / PRESSING
// Sources: Google Maps business listings (Nov 2026), Go Africa Online
// (pressings page), Djibouti YP, Baoobab, Dahaboo.
// ─────────────────────────────────────────────────────────────────────────────

const laundryItemCatalog = [
  { id: 'shirts', label: 'Shirt', price: 700, category: 'unit' as const, spec: null },
  { id: 't_shirt', label: 'T-Shirt', price: 500, category: 'unit' as const, spec: null },
  { id: 'polo', label: 'Polo', price: 500, category: 'unit' as const, spec: null },
  { id: 'trouser', label: 'Trouser', price: 800, category: 'unit' as const, spec: null },
  { id: 'blazer', label: 'Blazer', price: 1500, category: 'unit' as const, spec: null },
  { id: 'suit_2_pieces', label: 'Suit 2 pieces', price: 2000, category: 'unit' as const, spec: null },
  { id: 'suit_3_pieces', label: 'Suit 3 pieces', price: 2700, category: 'unit' as const, spec: null },
  { id: 'jacket', label: 'Jacket', price: 1500, category: 'unit' as const, spec: null },
  { id: 'dress', label: 'Dress', price: 1200, category: 'unit' as const, spec: null },
  {
    id: 'wash_fold_10_20',
    label: 'Wash & Fold 10-20 pieces',
    price: 6000,
    category: 'group' as const,
    spec: '10 to 20 pieces',
  },
  {
    id: 'wash_fold_21_30',
    label: 'Wash & Fold 21-30 pieces',
    price: 12000,
    category: 'group' as const,
    spec: '21 to 30 pieces',
  },
  {
    id: 'wash_fold_31_40',
    label: 'Wash & Fold 31-40 pieces',
    price: 14500,
    category: 'group' as const,
    spec: '31 to 40 pieces',
  },
];

const laundryConfig = (overrides: {
  turnaroundHours?: number;
  minNoticeHours?: number;
  maxAdvanceDays?: number;
  deliveryFee?: number;
  taxRatePercent?: number;
  pickupSlots?: string[];
} = {}): Prisma.InputJsonValue => ({
  itemCatalog: laundryItemCatalog.map((item) => ({
    id: item.id,
    label: item.label,
    price: item.price,
    category: item.category,
    spec: item.spec,
  })),
  pickupSlots: overrides.pickupSlots ?? [
    '08:00 - 10:00',
    '10:00 - 12:00',
    '14:00 - 16:00',
    '16:00 - 18:00',
  ],
  turnaroundHours: overrides.turnaroundHours ?? 26,
  minNoticeHours: overrides.minNoticeHours ?? 0,
  maxAdvanceDays: overrides.maxAdvanceDays ?? 5,
  taxRatePercent: overrides.taxRatePercent ?? 8,
  deliveryFee: overrides.deliveryFee ?? 0,
});

const laundry = (input: LaundryInput): LaundryInput => ({
  active: true,
  iconUrl: null,
  cityZone: ZONES,
  bookingConfigJson: laundryConfig(),
  ...input,
});

const laundries: LaundryInput[] = [
  laundry({
    id: 'l1',
    name: 'Laundry King Djibouti',
    description:
      'Wash, dry and fold laundry at Avenue Mahamoud Haid, Djibouti. Rated 5/5 from 9 Google reviews; customers note careful, good-smelling laundry returned in about 24 hours. Priced per item. Hours Sunday–Thursday 07:00–13:00 and 16:00–20:00, Saturday 08:00–13:00 and 16:00–20:00, Friday closed. Phone +253 21 25 35 35. Starting price covers a 10–20 piece wash & fold order; final price confirmed by the shop.',
    price: 6000,
    unit: 'per order',
    bookingConfigJson: laundryConfig({ turnaroundHours: 24 }),
  }),
  laundry({
    id: 'l2',
    name: 'Blanchisserie & Pressing Rex',
    description:
      'Dry-cleaning and pressing at Bld Salines / Salines Ouest (face Nougaprix), Djibouti. Shirts, suits, dresses, coats and professional linen for hotels and restaurants. Phone +253 21 35 15 18. Starting price is for one shirt; confirm exact tariffs in shop.',
    price: 700,
    unit: 'per item',
  }),
  laundry({
    id: 'dj-laundry-pressing-one',
    name: 'Blanchisserie Pressing One',
    description:
      'Laundry and pressing on Avenue Georges Clemenceau, Djibouti, open 24 hours a day, 7 days a week. Phone +253 21 35 12 16. Starting price is for one shirt; confirm exact tariffs in shop.',
    price: 700,
    unit: 'per item',
    bookingConfigJson: laundryConfig({ turnaroundHours: 12 }),
  }),
  laundry({
    id: 'dj-laundry-9-pressing',
    name: '9 Pressing',
    description:
      'Cleaners and pressing in Héron, Djibouti, rated 5/5 from 9 Google reviews for fast, high-quality garment care. Hours Sunday–Thursday 07:00–13:00 and 16:00–21:00, Saturday 07:00–13:00 and 16:00–21:00, Friday closed. Phone +253 77 55 99 99. Starting price is for one shirt.',
    price: 700,
    unit: 'per item',
    bookingConfigJson: laundryConfig({ turnaroundHours: 24 }),
  }),
  laundry({
    id: 'l4',
    name: 'Djibouti Landry',
    description:
      'Laundry service near 11.5692844, 43.1462345, Djibouti, rated 4.3/5 from 6 Google reviews for good service, friendly staff and reasonable prices. Phone +253 21 35 99 50. Starting price covers a 10–20 piece wash & fold order; confirm details with the shop.',
    price: 6000,
    unit: 'per order',
  }),
  laundry({
    id: 'l5',
    name: 'Small Laundry',
    description:
      'Drop-off laundry at 11.5426829, 43.155579, Djibouti, rated 4/5 on Google: clothes washed, dried, folded and ready the next day; customers may bring their own detergent or dryer sheets. Hours Sunday–Thursday 06:30–08:00 and 16:30–20:00, Friday 16:00–20:00, Saturday 08:30–11:30 and 16:30–20:00. Starting price covers a 10–20 piece wash & fold order.',
    price: 6000,
    unit: 'per order',
    bookingConfigJson: laundryConfig({ turnaroundHours: 24 }),
  }),
  laundry({
    id: 'l6',
    name: 'Main Laundry Self Service',
    description:
      'Self-service laundromat at 11.5432979, 43.1506454, Djibouti, open 24 hours a day. Many washers and dryers, seating and bookshelves while you wait. Rated 3/5 from 1 Google review. Starting price is indicative per load; confirm on site.',
    price: 1000,
    unit: 'per load',
    bookingConfigJson: laundryConfig({ turnaroundHours: 2, minNoticeHours: 0 }),
  }),
  laundry({
    id: 'dj-laundry-self-service',
    name: 'Self Service Laundry',
    description:
      'Self-service laundromat at 11.5436842, 43.1553711, Djibouti, open 24 hours a day, 7 days a week. Starting price is indicative per load; confirm on site.',
    price: 1000,
    unit: 'per load',
    bookingConfigJson: laundryConfig({ turnaroundHours: 2, minNoticeHours: 0 }),
  }),
  laundry({
    id: 'dj-laundry-pressing-haramouss',
    name: 'Pressing Haramouss',
    description:
      'Dry-cleaning and pressing in Haramouss, Djibouti (11.568082, 43.163974), listed in OSM and Arabe Souqna directories. No public phone number found: visit in person or ask the app team to add the number once confirmed. Starting price is for one shirt; confirm tariffs in shop.',
    price: 700,
    unit: 'per item',
  }),
];

// ─────────────────────────────────────────────────────────────────────────────
// CARS FOR RENT
// Cars are Products with moduleType=RIDE and metadata.rentalCar=true.
// Sources: Dahaboo rental ads (Nov–Dec 2026), Tata Tour Djibouti
// (tata-tour.com), CarTrawler/Bocubo market rates (Dec 2026).
// ─────────────────────────────────────────────────────────────────────────────

type CarSpec = {
  seats: number;
  transmission: string;
  fuelType: string;
  year?: number;
  mileage?: string;
  badge?: string | null;
  features: string[];
  description: string;
  agency: string;
  agencyPhone?: string | null;
  location?: string | null;
  depositDjf?: number | null;
  minDays?: number | null;
  sourceUrl?: string | null;
};

const rentalCar = (
  id: string,
  name: string,
  type: string,
  price: number,
  image: string,
  spec: CarSpec,
): ProductInput => ({
  id,
  moduleType: ModuleType.RIDE,
  name,
  brand: type,
  description: spec.description,
  price,
  unit: 'per day',
  badge: spec.badge ?? null,
  imageUrlsJson: [image],
  featuresJson: spec.features,
  tagsJson: [type, 'Car rental', spec.agency],
  inStock: true,
  cityZone: ZONES,
  metadata: {
    rentalCar: true,
    type,
    seats: spec.seats,
    transmission: spec.transmission,
    fuelType: spec.fuelType,
    year: spec.year ?? 0,
    mileage: spec.mileage ?? 'Unlimited',
    agency: spec.agency,
    agencyPhone: spec.agencyPhone ?? null,
    location: spec.location ?? null,
    depositDjf: spec.depositDjf ?? null,
    minDays: spec.minDays ?? null,
    sourceUrl: spec.sourceUrl ?? null,
    currency: 'DJF',
  } as Prisma.InputJsonValue,
});

const IMG = {
  economy:
    'https://images.unsplash.com/photo-1549317661-bd32c8ce0db2?auto=format&fit=crop&w=1200&q=85',
  small:
    'https://images.unsplash.com/photo-1560958089-b8a1929cea89?auto=format&fit=crop&w=1200&q=85',
  suv: 'https://images.unsplash.com/photo-1519641471654-76ce0107ad1b?auto=format&fit=crop&w=1200&q=85',
  suvDark:
    'https://images.unsplash.com/photo-1568605114967-8130f3a36994?auto=format&fit=crop&w=1200&q=85',
  pickup:
    'https://images.unsplash.com/photo-1533473359331-0135ef1b58bf?auto=format&fit=crop&w=1200&q=85',
  premium:
    'https://images.unsplash.com/photo-1494976388531-d1058494cdd8?auto=format&fit=crop&w=1200&q=85',
};

const cars: ProductInput[] = [
  rentalCar(
    'dj-car-toyota-yaris',
    'Toyota Yaris (Petrol, Automatic)',
    'Economy',
    6500,
    IMG.economy,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 0,
      badge: 'Min 3 days',
      features: [
        'Automatic air conditioning',
        'Low fuel consumption',
        'Comfortable interior',
        '5 seats, 2 bags',
      ],
      description:
        'Toyota Yaris petrol automatic from a Djibouti private owner via Dahaboo. 6,500 DJF/day for 3 days to 3 weeks; 5,500 DJF/day from 1 month. Minimum 3 days. Deposit 50,000 DJF (negotiable). Copy of ID required; fuel at customer expense. Book through the app and the local owner confirms availability.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      depositDjf: 50000,
      minDays: 3,
      sourceUrl:
        'https://www.dahaboo.com/ad/location-toyota-yaris-et-suzuki-dzire-essence-377106.html',
    },
  ),
  rentalCar(
    'dj-car-suzuki-dzire-2023',
    'Suzuki Dzire 2023 (Petrol, Automatic)',
    'Economy',
    7000,
    IMG.economy,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 2023,
      badge: 'From 5,000 FDJ long-term',
      features: [
        'Automatic',
        'Full-options trim',
        'Air conditioning',
        'Touchscreen with Bluetooth',
        'Reversing camera',
        'Alloy wheels',
        'Low fuel consumption',
      ],
      description:
        'Suzuki Dzire 2023 petrol automatic, like-new, from a Djibouti owner via Dahaboo. Rates per vehicle: 8–20 days 7,000 DJF/day; 21–30 days 6,000 DJF/day; over 30 days 5,000 DJF/day. Short or long term; rental insurance included. Deposit 50,000 DJF. Book through the app for confirmation.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      depositDjf: 50000,
      minDays: 8,
      sourceUrl:
        'https://www.dahaboo.com/ad/location-suzuki-dzire-2023-essence-boite-automatique-etat-neuf-377890.html',
    },
  ),
  rentalCar(
    'dj-car-suzuki-swift',
    'Suzuki Swift (Petrol, Automatic)',
    'Economy',
    7000,
    IMG.small,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 0,
      badge: 'Insurance included',
      features: [
        'Automatic',
        'Full-options trim',
        'Air conditioning',
        'Touchscreen with Bluetooth',
        'Reversing camera',
        'Alloy wheels',
      ],
      description:
        'Suzuki Swift automatic, offered alongside the Suzuki Dzire by the same Djibouti owner via Dahaboo. Rates per vehicle: 8–20 days 7,000 DJF/day; 21–30 days 6,000 DJF/day; over 30 days 5,000 DJF/day. Rental insurance included; deposit 50,000 DJF. Book through the app for confirmation.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      depositDjf: 50000,
      minDays: 8,
      sourceUrl:
        'https://www.dahaboo.com/ad/location-suzuki-dzire-2023-essence-boite-automatique-etat-neuf-377890.html',
    },
  ),
  rentalCar(
    'dj-car-hyundai-tucson',
    'Hyundai Tucson (Diesel, Automatic)',
    'SUV',
    9000,
    IMG.suv,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Diesel',
      year: 0,
      badge: 'Min 3 days',
      features: [
        'Air conditioning',
        'Bluetooth screen',
        'Reversing camera',
        'Economical diesel',
        'Well maintained',
      ],
      description:
        'Hyundai Tucson diesel automatic from a Djibouti owner via Dahaboo: air conditioning, Bluetooth screen, reversing camera, very economical diesel. 9,000 DJF/day, negotiable for long rentals. Minimum 3 days. Deposit 60,000 DJF (refundable); copy of ID and driving licence required. Book through the app for confirmation.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      depositDjf: 60000,
      minDays: 3,
      sourceUrl:
        'https://www.dahaboo.com/ad/hyundai-tucson-a-louer-boite-automatique-diesel-confort-moderne-372392.html',
    },
  ),
  rentalCar(
    'dj-car-suzuki-spresso',
    'Suzuki S-Presso (Automatic)',
    'Economy',
    5000,
    IMG.small,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 0,
      badge: 'Best price',
      features: ['Automatic', 'Excellent condition', 'Available anytime', 'Compact city car'],
      description:
        'Suzuki S-Presso automatic in excellent condition, available at any time, from a Djibouti owner via Dahaboo. 5,000 DJF/day. Book through the app for confirmation.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      sourceUrl:
        'https://www.dahaboo.com/ad/suzuki-spresso-automatique-en-excellent-etat-a-louer-378040.html',
    },
  ),
  rentalCar(
    'dj-car-hardtop-4x4',
    '4x4 Hardtop (Automatic)',
    '4x4',
    28000,
    IMG.suvDark,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Diesel',
      year: 0,
      mileage: '1,000 km',
      badge: '4x4',
      features: ['4x4', 'Automatic', 'Air conditioning'],
      description:
        'Automatic 4x4 Hardtop for rent in Djibouti via Dahaboo: comfortable, air-conditioned, listed at 28,000 DJF/day with 1,000 km included. Book through the app for confirmation.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      sourceUrl:
        'https://www.dahaboo.com/ad/location-hardtop-avec-boite-automatique-confort-assure-378589.html',
    },
  ),
  rentalCar(
    'dj-car-nissan-np300',
    'Nissan NP300 Hardbody 4x4 Double Cab',
    'Pickup',
    11667,
    IMG.pickup,
    {
      seats: 5,
      transmission: 'Manual',
      fuelType: 'Diesel',
      year: 0,
      badge: 'Monthly 350,000 FDJ',
      features: ['Double cab', '4x4', 'Spacious & robust', 'Clean interior'],
      description:
        'Nissan NP300 Hardbody 4x4 double cab for rent in Djibouti via Dahaboo. Monthly rate 350,000 DJF; 6-month commitment 300,000 DJF/month (about 10,000 DJF/day). The daily price shown is the monthly rate divided by 30. Book through the app for confirmation.',
      agency: 'Local owner (Dahaboo)',
      location: 'Djibouti-ville',
      sourceUrl:
        'https://www.dahaboo.com/ad/nissan-np300-hardbody-4x4-double-cabine-robuste-et-confortable-378537.html',
    },
  ),
  rentalCar(
    'dj-car-tata-toyota-hilux',
    'Toyota Hilux 4x4 Pickup',
    '4x4',
    21326,
    IMG.pickup,
    {
      seats: 5,
      transmission: 'Manual',
      fuelType: 'Diesel',
      year: 2022,
      mileage: '300 km/day self-drive',
      badge: '4x4 Expedition',
      features: [
        '4x4 with low range',
        'Air conditioning',
        'Roof rack',
        'Tow bar',
        'Snorkel',
        'GPS desert tracks',
        'Recovery equipment',
      ],
      description:
        'Toyota Hilux 4x4 pickup (2022, 2.8L turbo diesel, 6-speed manual) from Tata Tour Djibouti: $120/day self-drive (300 km/day limit, fuel not included) or $180/day with professional driver (fuel and unlimited mileage included). Refundable deposit $500. Full insurance and 24/7 support. Price shown: $120/day at 177.72 DJF/USD. Contact Tata Tour: WhatsApp +253 77 07 01 13, phone +253 77 22 40 53, contact@tata-tour.com.',
      agency: 'Tata Tour Djibouti',
      agencyPhone: '+25377224053',
      location: 'Djibouti City (pickup 11.5886, 43.1456)',
      sourceUrl: 'https://www.tata-tour.com/en/cars/toyota-hilux-4x4-pickup-djibouti',
    },
  ),
  rentalCar(
    'dj-car-tata-mazda-cx5',
    'Mazda CX-5 SUV',
    'SUV',
    10663,
    IMG.suv,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 2023,
      mileage: '200 km/day self-drive',
      badge: 'Premium SUV',
      features: [
        'All-wheel drive',
        'Leather seats',
        'Reversing camera',
        'Air conditioning',
        'GPS navigation',
        'Bluetooth & USB',
        'Child seat on request',
      ],
      description:
        'Mazda CX-5 SUV (2023, automatic, petrol) from Tata Tour Djibouti: $60/day self-drive (200 km/day limit) or $100/day with professional driver (fuel included, unlimited mileage). Full insurance, 24/7 roadside assistance and airport pickup. Price shown: $60/day at 177.72 DJF/USD. Contact Tata Tour: WhatsApp +253 77 07 01 13, phone +253 77 22 40 53, contact@tata-tour.com.',
      agency: 'Tata Tour Djibouti',
      agencyPhone: '+25377224053',
      location: 'Djibouti City (pickup 11.5886, 43.1456)',
      sourceUrl: 'https://www.tata-tour.com/en/cars/mazda-cx-5-suv-djibouti',
    },
  ),
  rentalCar(
    'dj-car-toyota-rush-7-seats',
    'Toyota Rush (7 seats, Automatic)',
    'SUV',
    15740,
    IMG.suv,
    {
      seats: 7,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 0,
      badge: '7 seats',
      features: ['Automatic', 'Air conditioning', '7 seats', '2 bags'],
      description:
        'Toyota Rush 7-seat automatic SUV category offered by Djibouti rental partners on CarTrawler/Bocubo from €82/day (about 15,740 DJF/day at current exchange rates). Supplier, exact model and final price are confirmed at booking. Price shown is an indicative market starting rate.',
      agency: 'Djibouti rental partners (CarTrawler/Bocubo)',
      location: 'Djibouti',
      sourceUrl: 'https://www.bocubo.com/location-de-voiture/djibouti-djibouti-suv',
    },
  ),
  rentalCar(
    'dj-car-toyota-corolla-cross',
    'Toyota Corolla Cross (Automatic)',
    'SUV',
    16890,
    IMG.suvDark,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Petrol',
      year: 0,
      badge: 'Compact SUV',
      features: ['Automatic', 'Air conditioning', '5 seats', '3 bags'],
      description:
        'Toyota Corolla Cross automatic compact SUV offered by Djibouti rental partners on CarTrawler/Bocubo from €88/day (about 16,890 DJF/day at current exchange rates). Supplier, exact model and final price are confirmed at booking. Price shown is an indicative market starting rate.',
      agency: 'Djibouti rental partners (CarTrawler/Bocubo)',
      location: 'Djibouti',
      sourceUrl: 'https://www.bocubo.com/location-de-voiture/djibouti-djibouti-suv',
    },
  ),
  rentalCar(
    'dj-car-toyota-land-cruiser',
    'Toyota Land Cruiser (4x4)',
    '4x4',
    28980,
    IMG.suvDark,
    {
      seats: 5,
      transmission: 'Automatic',
      fuelType: 'Diesel',
      year: 0,
      badge: '4x4',
      features: ['4x4', 'Air conditioning', '5 seats', '6 bags'],
      description:
        'Toyota Land Cruiser 4x4 offered by Djibouti rental partners on CarTrawler/Bocubo from €151/day (about 28,980 DJF/day at current exchange rates). Supplier, exact model and final price are confirmed at booking. Price shown is an indicative market starting rate.',
      agency: 'Djibouti rental partners (CarTrawler/Bocubo)',
      location: 'Djibouti',
      sourceUrl: 'https://www.bocubo.com/location-de-voiture/djibouti-djibouti-suv',
    },
  ),
  rentalCar(
    'dj-car-toyota-prado',
    'Toyota Prado (7 seats, Automatic)',
    '4x4',
    41080,
    IMG.premium,
    {
      seats: 7,
      transmission: 'Automatic',
      fuelType: 'Diesel',
      year: 0,
      badge: '7 seats 4x4',
      features: ['4x4', 'Automatic', 'Air conditioning', '7 seats', '5 bags'],
      description:
        'Toyota Prado 7-seat automatic 4x4 offered by Djibouti rental partners on CarTrawler/Bocubo from €214/day (about 41,080 DJF/day at current exchange rates). Supplier, exact model and final price are confirmed at booking. Price shown is an indicative market starting rate.',
      agency: 'Djibouti rental partners (CarTrawler/Bocubo)',
      location: 'Djibouti',
      sourceUrl: 'https://www.bocubo.com/location-de-voiture/djibouti-djibouti-suv',
    },
  ),
];

// Invented / duplicate seed rows retired once the researched listings exist.
const RETIRED_DOCTOR_IDS = [
  'd10',
  'd11',
  'd12',
  'd13',
  'd15',
  'd16',
  'd17',
  'd18',
  'cb3e469b-c8cd-4975-a486-2d63303448ac',
];

const RETIRED_PRO_IDS = [
  'hsp-3',
  'hsp-6',
  'hsp-9',
  'hsp-10',
  'hsp-11',
  'hsp-12',
  'hsp-13',
  'hsp-14',
  'hsp-15',
  'hsp-16',
  'hsp-17',
  'hsp-18',
  'hsp-19',
  'hsp-20',
  'hsp-21',
  'hsp-22',
  'hsp-23',
  'f0accecf-122a-403a-9322-40ffad351c4e',
];

const RETIRED_LAUNDRY_IDS = [
  'l3',
  'l7',
  'l8',
  'l9',
  'l10',
  '1d5de191-fd63-4b8c-a629-e13243f8a021',
  'aef270e7-f8bb-4ca1-a657-31301cd133be',
];

const RETIRED_CAR_IDS = [
  'rental-car-yaris',
  'rental-car-tucson',
  'rental-car-hiace',
  'car-001',
  'car-002',
  'car-003',
  'car-004',
];

function withoutId<T extends { id: string }>(item: T): Omit<T, 'id'> {
  const { id: _id, ...rest } = item;
  return rest;
}

async function main() {
  const before = {
    doctors: await prisma.doctor.count(),
    pros: await prisma.homeServiceProvider.count(),
    laundries: await prisma.laundryService.count(),
    cars: await prisma.product.count({
      where: { metadata: { path: ['rentalCar'], equals: true } },
    }),
  };

  for (const item of doctors) {
    await prisma.doctor.upsert({
      where: { id: item.id },
      update: withoutId(item) as Prisma.DoctorUncheckedUpdateInput,
      create: item,
    });
  }

  for (const item of pros) {
    await prisma.homeServiceProvider.upsert({
      where: { id: item.id },
      update: withoutId(item) as Prisma.HomeServiceProviderUncheckedUpdateInput,
      create: item,
    });
  }

  for (const item of laundries) {
    await prisma.laundryService.upsert({
      where: { id: item.id },
      update: withoutId(item) as Prisma.LaundryServiceUncheckedUpdateInput,
      create: item,
    });
  }

  for (const item of cars) {
    await prisma.product.upsert({
      where: { id: item.id },
      update: withoutId(item) as Prisma.ProductUncheckedUpdateInput,
      create: item,
    });
  }

  // Retire placeholder seed rows. Move demo references to the matching real
  // listing first so booking/appointment history stays valid.
  await prisma.appointment.updateMany({
    where: { doctorId: 'd13' },
    data: { doctorId: 'd2' },
  });
  await prisma.appointment.updateMany({
    where: { doctorId: 'd16' },
    data: { doctorId: 'd5' },
  });

  await prisma.carRentalBooking.updateMany({
    where: { carId: { in: ['car-001', 'rental-car-yaris'] } },
    data: { carId: 'dj-car-toyota-yaris' },
  });
  await prisma.carRentalBooking.updateMany({
    where: { carId: { in: ['car-002', 'rental-car-tucson'] } },
    data: { carId: 'dj-car-hyundai-tucson' },
  });
  await prisma.carRentalBooking.updateMany({
    where: { carId: 'car-004' },
    data: { carId: 'dj-car-toyota-land-cruiser' },
  });

  await prisma.orderItem.updateMany({
    where: { productId: { in: ['car-001', 'rental-car-yaris'] } },
    data: { productId: 'dj-car-toyota-yaris' },
  });
  await prisma.orderItem.updateMany({
    where: { productId: { in: ['car-002', 'rental-car-tucson'] } },
    data: { productId: 'dj-car-hyundai-tucson' },
  });
  await prisma.orderItem.updateMany({
    where: { productId: 'car-004' },
    data: { productId: 'dj-car-toyota-land-cruiser' },
  });
  await prisma.orderItem.updateMany({
    where: { productId: { in: ['car-003', 'rental-car-hiace'] } },
    data: { productId: null },
  });

  const retiredDoctors = await prisma.doctor.deleteMany({
    where: { id: { in: RETIRED_DOCTOR_IDS } },
  });
  const retiredPros = await prisma.homeServiceProvider.deleteMany({
    where: {
      OR: [{ id: { in: RETIRED_PRO_IDS } }, { name: 'New' }],
    },
  });
  const retiredLaundries = await prisma.laundryService.deleteMany({
    where: {
      OR: [{ id: { in: RETIRED_LAUNDRY_IDS } }, { name: 'Wash & Fold' }],
    },
  });
  const retiredCars = await prisma.product.deleteMany({
    where: { id: { in: RETIRED_CAR_IDS } },
  });
  console.log('Retired placeholder rows:', {
    doctors: retiredDoctors.count,
    pros: retiredPros.count,
    laundries: retiredLaundries.count,
    cars: retiredCars.count,
  });

  const after = {
    doctors: await prisma.doctor.count(),
    pros: await prisma.homeServiceProvider.count(),
    laundries: await prisma.laundryService.count(),
    cars: await prisma.product.count({
      where: { metadata: { path: ['rentalCar'], equals: true } },
    }),
  };

  console.log('Djibouti City listings import completed.');
  console.log('Doctors:', before.doctors, '->', after.doctors);
  console.log('Home service pros:', before.pros, '->', after.pros);
  console.log('Laundry services:', before.laundries, '->', after.laundries);
  console.log('Rental cars:', before.cars, '->', after.cars);
}

main()
  .then(async () => {
    await prisma.$disconnect();
  })
  .catch(async (error) => {
    console.error('Import failed:', error);
    await prisma.$disconnect();
    process.exit(1);
  });
