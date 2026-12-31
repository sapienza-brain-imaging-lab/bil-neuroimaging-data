/* The GeodesicApi class offers methods which correspond
to the operations allowed from the MATLAB side */

#include "geodesic_mex_algorithm.h"
#include "mex.h"

class GeodesicApi {
private:
  GeodesicAlgorithm mAlgorithm;

public:
  GeodesicApi(size_t num_vertices, const double *vertices, size_t num_triangles,
              const unsigned *triangles)
      : mAlgorithm(num_vertices, vertices, num_triangles, triangles) {}

  mxArray *dist(size_t n, const unsigned *sources) {
    mAlgorithm.setupSources(n, sources);
    mAlgorithm.setupMaxDistance(0);

    mxArray *matrix = mxCreateDoubleMatrix(1, n * (n - 1) / 2, mxREAL);
    double *distances = mxGetDoubles(matrix);
    for (size_t i = 0; i < n - 1; ++i) {
      mAlgorithm.setupDestinations(n - i - 1, ++sources);
      mAlgorithm.propagate(i);
      distances = mAlgorithm.fullDistances(distances);
    }
    return matrix;
  }

  mxArray *dist2(size_t num_sources, const unsigned *sources,
                 size_t num_destinations, const unsigned *destinations) {
    mAlgorithm.setupSources(num_sources, sources);
    mAlgorithm.setupDestinations(num_destinations, destinations);
    mAlgorithm.setupMaxDistance(0);

    mxArray *matrix =
        mxCreateDoubleMatrix(num_destinations, num_sources, mxREAL);
    double *distances = mxGetDoubles(matrix);
    for (size_t i = 0; i < num_sources; ++i) {
      mAlgorithm.propagate(i);
      distances = mAlgorithm.fullDistances(distances);
    }
    return matrix;
  }

  mxArray *all(size_t num_sources, const unsigned *sources) {
    mAlgorithm.setupSources(num_sources, sources);
    mAlgorithm.setupDestinations(0, NULL);
    mAlgorithm.setupMaxDistance(10e100);

    mxArray *matrix =
        mxCreateDoubleMatrix(mAlgorithm.numVertices(), num_sources, mxREAL);
    double *distances = mxGetDoubles(matrix);
    for (size_t i = 0; i < num_sources; ++i) {
      mAlgorithm.propagate(i);
      distances = mAlgorithm.fullDistances(distances);
    }
    return matrix;
  }

  mxArray *within(size_t num_sources, const unsigned *sources,
                  double max_distance) {
    mAlgorithm.setupSources(num_sources, sources);
    mAlgorithm.setupDestinations(0, NULL);
    mAlgorithm.setupMaxDistance(max_distance);

    std::vector<unsigned> destinations;
    std::vector<double> distances;
    size_t numVertices = mAlgorithm.numVertices();
    size_t expectedSize = num_sources * max_distance * 4;
    destinations.reserve(expectedSize);
    distances.reserve(expectedSize);
    for (size_t i = 0; i < num_sources; ++i) {
      mAlgorithm.propagate(i);
      mAlgorithm.sparseDistances(destinations, distances, i * numVertices);
    }

    mxArray *matrix = mxCreateDoubleMatrix(2, destinations.size(), mxREAL);
    double *results = mxGetDoubles(matrix);
    for (size_t i = 0; i < destinations.size(); ++i) {
      results[i * 2] = destinations[i];
      results[i * 2 + 1] = distances[i];
    }
    return matrix;
  }
};