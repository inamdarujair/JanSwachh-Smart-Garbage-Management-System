/**
 * Seed script for Garbage Vulnerable Points (GVPs).
 *
 * By default, uses the sanitized sample dataset at backend/data/gvp_sample_dataset.json.
 * Authorized municipal users can supply their own .xlsx or .json dataset via GVP_DATASET_PATH.
 *
 * Disabled in NODE_ENV=production unless ALLOW_SEED_IN_PRODUCTION=true is explicitly set.
 */
const fs = require('fs');
const path = require('path');
const XLSX = require('xlsx');
require('dotenv').config();

const connectDB = require('./src/config/db');
const GVP = require('./src/models/GVP');

const SAMPLE_DATASET_PATH = path.join(__dirname, 'data', 'gvp_sample_dataset.json');

function resolveDatasetPath() {
  const customPath = process.env.GVP_DATASET_PATH?.trim();
  if (customPath) {
    const resolved = path.isAbsolute(customPath) ? customPath : path.resolve(__dirname, customPath);
    if (!fs.existsSync(resolved)) {
      throw new Error(`Custom GVP_DATASET_PATH not found: ${resolved}`);
    }
    console.log(`[SEED] Using custom authorized dataset: ${resolved}`);
    return resolved;
  }

  if (fs.existsSync(SAMPLE_DATASET_PATH)) {
    console.log(`[SEED] Using sanitized sample dataset: ${SAMPLE_DATASET_PATH}`);
    return SAMPLE_DATASET_PATH;
  }

  throw new Error('No GVP dataset found. Provide GVP_DATASET_PATH or ensure backend/data/gvp_sample_dataset.json exists.');
}

function loadRows(filePath) {
  if (filePath.toLowerCase().endsWith('.json')) {
    const parsed = JSON.parse(fs.readFileSync(filePath, 'utf8'));
    if (!Array.isArray(parsed)) {
      throw new Error('JSON GVP dataset must be an array of objects.');
    }
    return parsed;
  }
  const wb = XLSX.readFile(filePath);
  const sheetName = wb.SheetNames[0];
  return XLSX.utils.sheet_to_json(wb.Sheets[sheetName], { defval: '' });
}

async function seedGVPs() {
  try {
    if (process.env.NODE_ENV === 'production' && process.env.ALLOW_SEED_IN_PRODUCTION !== 'true') {
      throw new Error('GVP seeding is disabled in production. Set ALLOW_SEED_IN_PRODUCTION=true for controlled imports.');
    }

    await connectDB();
    console.log('[SEED] Connected to MongoDB for GVP dataset import...');

    const filePath = resolveDatasetPath();
    const rawRows = loadRows(filePath);
    console.log(`[SEED] Loaded ${rawRows.length} rows from dataset.`);

    const validRecords = [];
    let invalidCount = 0;
    let duplicateCount = 0;
    const seenKeys = new Set();

    rawRows.forEach((r) => {
      const prabhag = (r['Prabhag Samiti Name'] || r.prabhagSamitiName || '').toString().trim();
      const wardKey = Object.keys(r).find((k) => k.trim().toLowerCase().startsWith('ward'));
      const ward = (r.wardNumber ?? (wardKey ? r[wardKey] : '') ?? '').toString().trim();
      const address = (r['GVP Spot Address'] || r.address || '').toString().trim();
      const lat = parseFloat(r['Latitude'] ?? r.latitude);
      const lon = parseFloat(r['Longitude'] ?? r.longitude);
      const areaType = (r['Type of Area '] || r['Type of Area'] || r.typeOfArea || '').toString().trim();
      const gvpAge = r['How long the GVP spot has existed?\r\n(in month)'] || r['How long the GVP spot has existed? (in month)'] || r.gvpAgeMonths || '';
      const wasteType = r['Type of Waste Collected'] || r.typeOfWasteCollected || '';
      const workStatus = r['Work Status'] || r.workStatus || 'Active';

      if (Number.isNaN(lat) || Number.isNaN(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
        invalidCount++;
        return;
      }

      if (!address && !prabhag) {
        invalidCount++;
        return;
      }

      const coordKey = `${lat.toFixed(6)},${lon.toFixed(6)}`;
      const compositeKey = `${prabhag.toLowerCase()}|${ward.toLowerCase()}|${address.toLowerCase()}|${coordKey}`;
      if (seenKeys.has(compositeKey)) {
        duplicateCount++;
        return;
      }
      seenKeys.add(compositeKey);

      const metadata = {
        prabhagSamitiName: prabhag,
        wardNumber: ward,
        typeOfArea: areaType,
        gvpAgeMonths: gvpAge,
        typeOfWasteCollected: wasteType,
        workStatus,
        isSanitizedSample: Boolean(r.isSanitizedSample),
      };

      validRecords.push({
        location: {
          type: 'Point',
          coordinates: [lon, lat],
        },
        address: address || `Zone ${prabhag} Ward ${ward}`,
        status: 'active',
        severity: areaType.toLowerCase().includes('commercial') || areaType.toLowerCase().includes('transport') ? 'High' : 'Medium',
        complaintCount: 0,
        notes: JSON.stringify(metadata),
      });
    });

    console.log(`[SEED] Valid unique records ready: ${validRecords.length} (skipped invalid=${invalidCount}, duplicates=${duplicateCount})`);

    const deleted = await GVP.deleteMany({});
    console.log(`[SEED] Replaced ${deleted.deletedCount} previous GVP records.`);

    const created = await GVP.create(validRecords);
    console.log(`[SEED] Imported ${created.length} GVP records into MongoDB.`);
    process.exit(0);
  } catch (err) {
    console.error('[SEED ERROR] GVP import failed:', err.message);
    process.exit(1);
  }
}

seedGVPs();
