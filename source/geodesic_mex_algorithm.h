/* The GeodesicAlgorithm class simplifies the usage of the geodesic library,
offering a simple API to call individual methods in the library without any
reference to the internal data types used in the library */

#include "geodesic_algorithm_exact.h"

class GeodesicAlgorithm {
private:
  geodesic::Mesh *mMesh;
  geodesic::GeodesicAlgorithmBase *mAlgorithm;
  size_t mNumSources = 0;
  const unsigned *mSources = NULL;
  double mMaxPropagationDistance = 10e99;

  std::vector<geodesic::SurfacePoint> mStartPoints =
      std::vector<geodesic::SurfacePoint>(1);
  std::vector<geodesic::SurfacePoint> mStopPoints =
      std::vector<geodesic::SurfacePoint>(0);
  bool mSparseResult = false;
  geodesic::SurfacePoint mDestination;

public:
  GeodesicAlgorithm(size_t num_vertices, const double *vertices,
                    size_t num_triangles, const unsigned *triangles) {
    mMesh = new geodesic::Mesh;
    mMesh->initialize_mesh_data(num_vertices, vertices, num_triangles,
                                triangles);
    mAlgorithm = new geodesic::GeodesicAlgorithmExact(mMesh);
  }

  ~GeodesicAlgorithm() {
    delete mAlgorithm;
    delete mMesh;
  }

  inline long numVertices() { return mMesh->vertices().size(); }

  // Define a set of source points by specifying their number and their indices
  void setupSources(size_t numSources = 0, const unsigned *sources = NULL) {
    mNumSources = numSources;
    mSources = sources;
  }

  // Define a set of destination points by specifying their number and their
  // indices
  void setupDestinations(size_t num_stop_points = 0,
                         const unsigned *stop_points = NULL) {
    std::vector<geodesic::Vertex> &vertices = mMesh->vertices();
    mStopPoints.resize(num_stop_points);
    for (size_t i = 0; i < num_stop_points; ++i)
      fillSurfacePoint(mStopPoints[i], vertices[stop_points[i]]);
  }

  // Define the maximum propagation distance
  void setupMaxDistance(double stop_distance = 10e100) {
    mMaxPropagationDistance = stop_distance;
  }

  // Propagate from the i-th specified source
  inline void propagate(unsigned index) {
    fillSurfacePoint(mStartPoints[0], mMesh->vertices()[mSources[index]]);
    mAlgorithm->propagate(mStartPoints, mMaxPropagationDistance, &mStopPoints);
  }

  // Compute distances from the last propagated source to all destinations
  // (distances should point to an allocated buffer with one item per
  // destination, or one item per vertex if zero destinations were specified)
  double *fullDistances(double *distances) {
    std::vector<geodesic::Vertex> &vertices = mMesh->vertices();
    size_t num_destinations = mStopPoints.size();
    if (num_destinations == 0) {
      num_destinations = vertices.size();
      for (size_t i = 0; i < num_destinations; ++i)
        computeDistance(vertices[i], distances++);
    } else {
      for (size_t i = 0; i < num_destinations; ++i)
        computeDistance(mStopPoints[i], distances++);
    }
    return distances;
  }

  // Compute distances from the last propagated source to all destinations,
  // accumulating all valid distances and their indices into a vector
  void sparseDistances(std::vector<unsigned> &destinations,
                       std::vector<double> &distances, unsigned offset = 0) {
    std::vector<geodesic::Vertex> &vertices = mMesh->vertices();
    double distance;
    size_t num_destinations = mStopPoints.size();
    if (num_destinations == 0) {
      num_destinations = vertices.size();
      for (size_t i = 0; i < num_destinations; ++i) {
        computeDistance(vertices[i], &distance);
        if (distance != 1e100) {
          destinations.push_back(offset + i);
          distances.push_back(distance);
        }
      }
    } else {
      for (size_t i = 0; i < num_destinations; ++i) {
        computeDistance(mStopPoints[i], &distance);
        if (distance != 1e100) {
          destinations.push_back(offset + i);
          distances.push_back(distance);
        }
      }
    }
  }

private:
  inline void computeDistance(geodesic::SurfacePoint &point, double *distance) {
    fillSurfacePoint(mDestination, *((geodesic::Vertex *)point.base_element()));
    mAlgorithm->best_source(mDestination, *distance);
  }

  inline void computeDistance(geodesic::Vertex &vertex, double *distance) {
    fillSurfacePoint(mDestination, vertex);
    mAlgorithm->best_source(mDestination, *distance);
  }

  inline void fillSurfacePoint(geodesic::SurfacePoint &point,
                               geodesic::Vertex &vertex) {
    point.set(vertex.xyz());
    point.base_element() = &vertex;
  }
};