const fs = require('fs');
const path = require('path');
const XLSX = require('xlsx');
require('dotenv').config();

const connectDB = require('./src/config/db');
const GVP = require('./src/models/GVP');

const PRIMARY_EXCEL_PATH = 'U:\\Downloads\\GVP identified Spots.xlsx';
const FALLBACK_EXCEL_PATH = path.join(__dirname, 'data', 'GVP identified Spots.xlsx');

function getExcelFilePath() {
  if (fs.existsSync(PRIMARY_EXCEL_PATH)) {
    console.log(`[SEED] Using primary dataset source of truth: ${PRIMARY_EXCEL_PATH}`);
    return PRIMARY_EXCEL_PATH;
  }
  if (fs.existsSync(FALLBACK_EXCEL_PATH)) {
    console.log(`[SEED] Using project-side copy: ${FALLBACK_EXCEL_PATH}`);
    return FALLBACK_EXCEL_PATH;
  }
  throw new Error(`GVP dataset Excel file not found at ${PRIMARY_EXCEL_PATH} or ${FALLBACK_EXCEL_PATH}`);
}

async function seedThaneGVPs() {
  try {
    await connectDB();
    console.log('[SEED] Connected to MongoDB for Thane GVP migration...');

    const filePath = getExcelFilePath();
    const wb = XLSX.readFile(filePath);
    const sheetName = wb.SheetNames[0];
    const rawRows = XLSX.utils.sheet_to_json(wb.Sheets[sheetName], { defval: '' });

    console.log(`[SEED] Reading complete Excel dataset. Total rows: ${rawRows.length}`);

    let validRecords = [];
    let invalidCount = 0;
    let duplicateCount = 0;
    let seenKeys = new Set();

    rawRows.forEach((r, idx) => {
      const excelRow = idx + 2;
      const sNo = r['S.No.'];
      const prabhag = (r['Prabhag Samiti Name'] || '').toString().trim();
      const wardKey = Object.keys(r).find(k => k.trim().toLowerCase().startsWith('ward'));
      const ward = wardKey ? r[wardKey].toString().trim() : '';
      const address = (r['GVP Spot Address'] || '').toString().trim();
      const latStr = r['Latitude'];
      const lonStr = r['Longitude'];
      const lat = parseFloat(latStr);
      const lon = parseFloat(lonStr);
      const areaType = (r['Type of Area '] || r['Type of Area'] || '').toString().trim();
      const gvpAge = r['How long the GVP spot has existed?\r\n(in month)'] || r['How long the GVP spot has existed? (in month)'] || '';
      const wasteQty = r['Quantity of Waste removed\r\n(in Kg)'] || r['Quantity of Waste removed (in Kg)'] || '';
      const wasteType = r['Type of Waste Collected'] || '';
      const citizens = r['No. of Citizens Participated'] || '';
      const workStatus = r['Work Status'] || 'In Progress';
      const scheduleDate = r['Date of GVP drive Schedule'] || '';

      // Validate coordinates
      if (latStr === '' || lonStr === '' || isNaN(lat) || isNaN(lon) || lat < 18.5 || lat > 20.0 || lon < 72.0 || lon > 74.0) {
        invalidCount++;
        return;
      }

      if (!address && !prabhag) {
        invalidCount++;
        return;
      }

      // Check duplicates by composite key
      const coordKey = `${lat.toFixed(6)},${lon.toFixed(6)}`;
      const compositeKey = `${prabhag.toLowerCase()}|${ward.toLowerCase()}|${address.toLowerCase()}|${coordKey}`;

      if (seenKeys.has(compositeKey)) {
        duplicateCount++;
        return;
      }

      seenKeys.add(compositeKey);

      // Metadata object storing unmapped fields safely
      const metadata = {
        sNo,
        prabhagSamitiName: prabhag,
        wardNumber: ward,
        typeOfArea: areaType,
        gvpAgeMonths: gvpAge,
        wasteQuantityKg: wasteQty,
        typeOfWasteCollected: wasteType,
        citizensParticipated: citizens,
        workStatus: workStatus,
        scheduleDate: scheduleDate,
      };

      const gvpDoc = {
        location: {
          type: 'Point',
          coordinates: [lon, lat], // GeoJSON standard: [longitude, latitude]
        },
        address: address || `Prabhag ${prabhag} Ward ${ward}`,
        status: 'active',
        severity: areaType.toLowerCase().includes('commercial') || areaType.toLowerCase().includes('transport') ? 'High' : 'Medium',
        complaintCount: 0,
        notes: JSON.stringify(metadata),
      };

      validRecords.push(gvpDoc);
    });

    console.log(`[SEED] Valid unique Thane records ready for import: ${validRecords.length}`);
    console.log(`[SEED] Invalid rows skipped: ${invalidCount}, Duplicate rows skipped: ${duplicateCount}`);

    // Safely remove only existing GVP records from gvps collection
    const deleted = await GVP.deleteMany({});
    console.log(`[SEED] Removed ${deleted.deletedCount} old GVP records from 'gvps' collection.`);

    // Insert new Thane GVP dataset
    const created = await GVP.create(validRecords);
    console.log(`[SEED] Successfully imported ${created.length} Thane GVP records into MongoDB!`);

    const finalCount = await GVP.countDocuments();
    console.log(`[SEED] Final GVP collection count: ${finalCount}`);

    process.exit(0);
  } catch (err) {
    console.error('[SEED ERROR] Migration failed:', err);
    process.exit(1);
  }
}

seedThaneGVPs();
