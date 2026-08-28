/**
 * Haversine formula to compute distance between two [lng, lat] coordinates in kilometers
 */
function haversineDistance(coord1, coord2) {
  const toRad = (angle) => (angle * Math.PI) / 180;
  const lng1 = coord1[0];
  const lat1 = coord1[1];
  const lng2 = coord2[0];
  const lat2 = coord2[1];

  const R = 6371; // Earth radius in kilometers
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);

  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);

  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c; // Distance in km
}

/**
 * Calculates total route distance for an array of coordinate points
 */
function calculatePathDistance(startCoord, gvpCoords) {
  if (!gvpCoords || gvpCoords.length === 0) return 0;
  let total = haversineDistance(startCoord, gvpCoords[0]);
  for (let i = 0; i < gvpCoords.length - 1; i++) {
    total += haversineDistance(gvpCoords[i], gvpCoords[i + 1]);
  }
  return total;
}

/**
 * 2-opt local search optimization to swap edges and remove route crossings
 */
function twoOptOptimize(tour, distanceMatrix) {
  let count = tour.length;
  if (count <= 3) return tour;

  let bestTour = [...tour];
  let improved = true;
  let maxIterations = 50;
  let iter = 0;

  while (improved && iter < maxIterations) {
    improved = false;
    iter++;

    for (let i = 0; i < count - 1; i++) {
      for (let k = i + 1; k < count; k++) {
        // Distance before swap: (i-1 -> i) + (k -> k+1)
        // Distance after swap: (i-1 -> k) + (i -> k+1)
        const d1 = (i === 0 ? 0 : distanceMatrix[bestTour[i - 1]][bestTour[i]]) +
                   (k === count - 1 ? 0 : distanceMatrix[bestTour[k]][bestTour[k + 1]]);

        const d2 = (i === 0 ? 0 : distanceMatrix[bestTour[i - 1]][bestTour[k]]) +
                   (k === count - 1 ? 0 : distanceMatrix[bestTour[i]][bestTour[k + 1]]);

        if (d2 < d1 - 0.0001) {
          // Perform 2-opt reverse swap between i and k
          const newTour = bestTour.slice(0, i);
          const reversedSegment = bestTour.slice(i, k + 1).reverse();
          const remaining = bestTour.slice(k + 1);
          bestTour = [...newTour, ...reversedSegment, ...remaining];
          improved = true;
        }
      }
    }
  }

  return bestTour;
}

/**
 * Core Route Optimization Engine:
 * Takes startLocation [lng, lat] and list of GVP objects (each with _id, location: { coordinates: [lng, lat] })
 * Returns optimized ordered list of GVP objects, total distance (km), estimated duration (min).
 */
function optimizeGvpRoute(startLocation, gvpItems) {
  if (!gvpItems || gvpItems.length === 0) {
    return {
      orderedGvps: [],
      totalDistance: 0,
      estimatedDuration: 0,
    };
  }

  const defaultStart = [72.9800, 19.2080]; // Thane District Center fallback
  const startCoord = Array.isArray(startLocation) && startLocation.length === 2 && !isNaN(startLocation[0])
    ? startLocation
    : defaultStart;

  const N = gvpItems.length;

  // Build distance matrix (0 to N-1 for GVPs, startCoord treated separately)
  const distMatrix = Array.from({ length: N }, () => Array(N).fill(0));
  const distFromStart = new Array(N);

  for (let i = 0; i < N; i++) {
    const coordI = gvpItems[i].location.coordinates;
    distFromStart[i] = haversineDistance(startCoord, coordI);
    for (let j = 0; j < N; j++) {
      if (i !== j) {
        distMatrix[i][j] = haversineDistance(coordI, gvpItems[j].location.coordinates);
      }
    }
  }

  // 1. Greedy Nearest Neighbor Construction
  const visited = new Array(N).fill(false);
  const tour = [];

  // Find nearest GVP from startLocation
  let current = 0;
  let minDist = distFromStart[0];
  for (let i = 1; i < N; i++) {
    if (distFromStart[i] < minDist) {
      minDist = distFromStart[i];
      current = i;
    }
  }

  visited[current] = true;
  tour.push(current);

  while (tour.length < N) {
    let nextIndex = -1;
    let closestDist = Infinity;

    for (let j = 0; j < N; j++) {
      if (!visited[j]) {
        if (distMatrix[current][j] < closestDist) {
          closestDist = distMatrix[current][j];
          nextIndex = j;
        }
      }
    }

    if (nextIndex !== -1) {
      visited[nextIndex] = true;
      tour.push(nextIndex);
      current = nextIndex;
    } else {
      break;
    }
  }

  // 2. 2-opt Refinement
  const optimizedTourIndices = twoOptOptimize(tour, distMatrix);

  // 3. Map back to ordered GVP items
  const orderedGvps = optimizedTourIndices.map((idx, seq) => ({
    gvp: gvpItems[idx],
    sequence: seq + 1,
  }));

  // 4. Calculate total distance & travel duration
  const orderedCoords = orderedGvps.map((item) => item.gvp.location.coordinates);
  const rawDistance = calculatePathDistance(startCoord, orderedCoords);
  // Add 15% road curvature factor for real city street navigation vs straight-line distance
  const totalDistance = Math.round(rawDistance * 1.15 * 10) / 10;

  // Average city driving/transit speed = 22 km/h + 4 minutes dwell time per GVP spot
  const travelTimeMinutes = (totalDistance / 22) * 60;
  const dwellTimeMinutes = N * 4;
  const estimatedDuration = Math.round(travelTimeMinutes + dwellTimeMinutes);

  return {
    orderedGvps,
    totalDistance,
    estimatedDuration,
  };
}

module.exports = {
  haversineDistance,
  calculatePathDistance,
  optimizeGvpRoute,
};
