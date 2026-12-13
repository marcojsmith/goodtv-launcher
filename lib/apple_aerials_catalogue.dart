// Apple TV Aerials that still play: the 1080p H.264 files listed in Apple's
// tvOS 13 catalogue (https://sylvan.apple.com/Aerials/resources-13.tar),
// checked reachable on 2026-12-13. The current 2x/entries.json lists HEVC
// files that Apple has removed (404), so the launcher uses this list.
// Each entry is (file name under https://sylvan.apple.com/Videos/, label).
const List<(String, String)> appleAerialsCatalogue = [
  (
    "comp_A114_C001_0305OT_v10_SDR_FINAL_22062018_SDR_2K_AVC.mov",
    "Southern California to Baja",
  ),
  ("comp_GL_G002_C002_PSNK_v03_SDR_PS_20180925_SDR_2K_AVC.mov", "Greenland"),
  (
    "comp_GMT026_363A_103NC_E1027_KOREA_JAPAN_NIGHT_v18_SDR_PS_20180907_SDR_2K_AVC.mov",
    "Korean and Japan Night",
  ),
  ("PA_A001_C007_SDR_20190717_SDR_2K_AVC.mov", "Palau Jellies"),
  (
    "comp_LA_A008_C004_ALTB_ED_FROM_FLAME_RETIME_v46_SDR_PS_20180917_SDR_2K_AVC.mov",
    "Los Angeles",
  ),
  ("g201_WH_D004_L014_SDR_20191031_SDR_2K_AVC.mov", "Humpback Whale"),
  ("comp_L007_C007_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "London"),
  (
    "comp_GMT312_162NC_139M_1041_AFRICA_NIGHT_v14_SDR_FINAL_20180706_SDR_2K_AVC.mov",
    "Africa Night",
  ),
  ("comp_CH_C002_C005_PSNK_v05_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov", "China"),
  (
    "comp_GL_G004_C010_PSNK_v04_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "Greenland",
  ),
  ("PA_A004_C003_SDR_20190719_SDR_2K_AVC.mov", "Palau Coral"),
  (
    "comp_LA_A005_C009_PSNK_ALT_v09_SDR_PS_201809134_SDR_2K_AVC.mov",
    "Los Angeles",
  ),
  (
    "comp_A009_C001_010181A_v09_SDR_PS_FINAL_20180725_SDR_2K_AVC.mov",
    "Sahara and Italy",
  ),
  ("DL_B002_C011_SDR_20191122_SDR_2K_AVC.mov", "California Dolphins"),
  (
    "comp_LA_A011_C003_DGRN_LNFIX_STAB_v57_SDR_PS_20181002_SDR_2K_AVC.mov",
    "Los Angeles",
  ),
  ("KP_A010_C002_SDR_20190717_SDR_2K_AVC.mov", "Kelp"),
  (
    "comp_N013_C004_PS_v01_SDR_PS_20180925_F1970F7193_SDR_2K_AVC.mov",
    "New York",
  ),
  (
    "comp_GMT329_113NC_396B_1105_ITALY_v03_SDR_FINAL_20180706_SDR_2K_AVC.mov",
    "Italy to Asia",
  ),
  ("g201_TH_803_A001_8_SDR_20191031_SDR_2K_AVC.mov", "Tahiti Waves"),
  ("comp_L012_c002_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "London"),
  ("comp_A105_C002_v06_SDR_FINAL_25062018_SDR_2K_AVC.mov", "Caribbean"),
  (
    "comp_A013_C012_0122D6_CC_v01_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "San Francisco",
  ),
  ("RS_A008_C010_SDR_20191218_SDR_2K_AVC.mov", "Red Sea Coral"),
  ("comp_CH_C007_C004_PSNK_v02_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov", "China"),
  (
    "comp_GMT314_139M_170NC_NORTH_AMERICA_AURORA__COMP_v22_SDR_20181206_v12CC_SDR_2K_AVC.mov",
    "North America Aurora",
  ),
  (
    "comp_LA_A006_C008_PSNK_ALL_LOGOS_v10_SDR_PS_FINAL_20180801_SDR_2K_AVC.mov",
    "Los Angeles",
  ),
  ("BO_A018_C029_SDR_20190812_SDR_2K_AVC.mov", "Barracuda"),
  (
    "comp_DB_D011_C010_PSNK_DENOISE_v19_SDR_PS_20180914_SDR_2K_AVC.mov",
    "Dubai",
  ),
  (
    "comp_A001_C004_1207W5_v23_SDR_FINAL_20180706_SDR_2K_AVC.mov",
    "West Africa to the Alps",
  ),
  (
    "comp_A083_C002_1130KZ_v04_SDR_PS_FINAL_20180725_SDR_2K_AVC.mov",
    "Iran and Afghanistan",
  ),
  ("PA_A002_C009_SDR_20190730_ALT01_SDR_2K_AVC.mov", "Palau Jellies"),
  (
    "comp_GMT308_139K_142NC_CARIBBEAN_DAY_v09_SDR_FINAL_22062018_SDR_2K_AVC.mov",
    "Caribbean Day",
  ),
  ("comp_HK_B005_C011_PSNK_v16_SDR_PS_20180914_SDR_2K_AVC.mov", "Hong Kong"),
  (
    "comp_GL_G010_C006_PSNK_NOSUN_v12_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "Greenland",
  ),
  (
    "comp_GMT306_139NC_139J_3066_CALI_TO_VEGAS_v08_SDR_PS_20180824_SDR_2K_AVC.mov",
    "California to Vegas",
  ),
  ("MEX_A006_C008_SDR_20190923_SDR_2K_AVC.mov", "Cownose Rays"),
  ("comp_N008_C009_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "New York"),
  (
    "comp_A015_C018_0128ZS_v03_SDR_PS_FINAL_20180709__SDR_2K_AVC.mov",
    "San Francisco",
  ),
  ("g201_TH_804_A001_8_SDR_20191031_SDR_2K_AVC.mov", "Tahiti Waves"),
  ("comp_LA_A006_C004_v01_SDR_FINAL_PS_20180730_SDR_2K_AVC.mov", "Los Angeles"),
  ("comp_H004_C009_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "Hawaii"),
  ("g201_CA_A016_C002_SDR_20191114_SDR_2K_AVC.mov", "California Kelp Forest"),
  ("comp_A108_C001_v09_SDR_FINAL_22062018_SDR_2K_AVC.mov", "Caribbean"),
  (
    "comp_GMT329_117NC_401C_1037_IRELAND_TO_ASIA_v48_SDR_PS_FINAL_20180725_F0F6300_SDR_2K_AVC.mov",
    "Ireland to Asia",
  ),
  (
    "comp_DB_D008_C010_PSNK_v21_SDR_PS_20180914_F0F16157_SDR_2K_AVC.mov",
    "Dubai",
  ),
  ("comp_C003_C003_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "China"),
  ("g201_AK_A003_C014_SDR_20191113_SDR_2K_AVC.mov", "Alaskan Jellies"),
  ("comp_H012_C009_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "Hawaii"),
  ("comp_H005_C012_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "Hawaii"),
  (
    "comp_GMT329_113NC_396B_1105_CHINA_v04_SDR_FINAL_20180706_F900F2700_SDR_2K_AVC.mov",
    "China",
  ),
  (
    "comp_LA_A009_C009_PSNK_v02_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "Los Angeles",
  ),
  ("FK_U009_C004_SDR_20191220_SDR_2K_AVC.mov", "Gray Reef Sharks"),
  ("comp_A050_C004_1027V8_v16_SDR_FINAL_20180706_SDR_2K_AVC.mov", "Nile Delta"),
  ("comp_DB_D002_C003_PSNK_v04_SDR_PS_20180914_SDR_2K_AVC.mov", "Dubai"),
  ("comp_CH_C007_C011_PSNK_v02_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov", "China"),
  ("BO_A012_C031_SDR_20190726_SDR_2K_AVC.mov", "Sea Stars"),
  (
    "comp_A105_C003_0212CT_FLARE_v10_SDR_PS_FINAL_20180711_SDR_2K_AVC.mov",
    "New Zealand",
  ),
  (
    "comp_LW_L001_C003__PSNK_DENOISE_v04_SDR_PS_FINAL_20180803_SDR_2K_AVC.mov",
    "Liwa",
  ),
  ("comp_HK_H004_C010_PSNK_v08_SDR_PS_20181009_SDR_2K_AVC.mov", "Hong Kong"),
  (
    "comp_A351_C001_v06_SDR_PS_20180725_SDR_2K_AVC.mov",
    "South Africa to North Asia",
  ),
  ("CR_A009_C007_SDR_20191113_SDR_2K_AVC.mov", "Costa Rica Dolphins"),
  (
    "comp_A001_C001_120530_v04_SDR_FINAL_20180706_SDR_2K_AVC.mov",
    "Atlantic Ocean to Spain and France",
  ),
  (
    "comp_A006_C003_1219EE_CC_v01_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "San Francisco",
  ),
  ("comp_DB_D001_C001_PSNK_v06_SDR_PS_20180824_SDR_2K_AVC.mov", "Dubai"),
  ("BO_A014_C023_SDR_20190717_F240F3709_SDR_2K_AVC.mov", "Jacks"),
  ("comp_N008_C003_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "New York"),
  (
    "comp_GMT110_112NC_364D_1054_AURORA_ANTARTICA__COMP_FINAL_v34_PS_SDR_20181107_SDR_2K_AVC.mov",
    "Antarctica",
  ),
  ("comp_L010_C006_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "London"),
  (
    "comp_1223LV_FLARE_v21_SDR_PS_FINAL_20180709_F0F5700_SDR_2K_AVC.mov",
    "San Francisco",
  ),
  (
    "comp_A103_C002_0205DG_v12_SDR_FINAL_20180706_SDR_2K_AVC.mov",
    "Africa and the Middle East",
  ),
  ("PA_A010_C007_SDR_20190717_SDR_2K_AVC.mov", "Palau Jellies"),
  ("comp_N003_C006_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "New York"),
  ("comp_C001_C005_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "China"),
  (
    "comp_A008_C007_011550_CC_v01_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "San Francisco",
  ),
  (
    "comp_GMT307_136NC_134K_8277_NY_NIGHT_01_v25_SDR_PS_20180907_SDR_2K_AVC.mov",
    "New York Night",
  ),
  ("BO_A014_C008_SDR_20190719_SDR_2K_AVC.mov", "Bumpheads"),
  ("comp_L004_C011_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "London"),
  ("comp_H004_C007_PS_v02_SDR_PS_20180925_SDR_2K_AVC.mov", "Hawaii"),
  ("comp_HK_H004_C013_t9_6M_HB_tag0.mov", "Hong Kong"),
  ("comp_H007_C003_PS_v01_SDR_PS_20180925_SDR_2K_AVC.mov", "Hawaii"),
  ("comp_DB_D001_C005_COMP_PSNK_v12_SDR_PS_20180912_SDR_2K_AVC.mov", "Dubai"),
  (
    "comp_A012_C014_1223PT_v53_SDR_PS_FINAL_20180709_F0F8700_SDR_2K_AVC.mov",
    "San Francisco",
  ),
  ("AK_A004_C012_SDR_20191217_SDR_2K_AVC.mov", "Alaskan Jellies"),
  ("comp_HK_H004_C008_PSNK_v19_SDR_PS_20180914_SDR_2K_AVC.mov", "Hong Kong"),
  ("comp_A007_C017_01156B_v02_SDR_PS_20180925_SDR_2K_AVC.mov", "San Francisco"),
  (
    "comp_LW_L001_C006_PSNK_DENOISE_v02_SDR_PS_FINAL_20180709_SDR_2K_AVC.mov",
    "Liwa",
  ),
  (
    "comp_GMT060_117NC_363D_1034_AUSTRALIA_v35_SDR_PS_FINAL_20180731_SDR_2K_AVC.mov",
    "Australia",
  ),
];
