/* The GeodesicSession class allows to store geodesic objects
across MATLAB calls, and access them by reference */

#include "geodesic_mex_api.h"

class GeodesicSession;
static std::vector<GeodesicSession *> sessions;

static double nextId = 1;

class GeodesicSession {
private:
  double mID;
  GeodesicApi mApi;

private:
  GeodesicSession(size_t num_vertices, const double *vertices,
                  size_t num_triangles, const unsigned *triangles)
      : mID(nextId++), mApi(num_vertices, vertices, num_triangles, triangles) {
    sessions.push_back(this);
  }

  ~GeodesicSession() {
    for (size_t i = 0; i < sessions.size(); ++i) {
      if (sessions[i]->mID == mID) {
        sessions.erase(sessions.begin() + i);
        return;
      }
    }
  }

  static GeodesicSession *search(double id) {
    for (size_t i = 0; i < sessions.size(); ++i) {
      if (sessions[i]->mID == id) {
        return sessions[i];
      }
    }
    mexErrMsgIdAndTxt("geodesic:session", "Invalid session ID.");
    return NULL;
  }

public:
  static double create(size_t num_vertices, const double *vertices,
                       size_t num_triangles, const unsigned *triangles) {
    GeodesicSession *session =
        new GeodesicSession(num_vertices, vertices, num_triangles, triangles);
    return session->mID;
  }

  static void remove(double id) {
    GeodesicSession *session = GeodesicSession::search(id);
    delete session;
  }

  static GeodesicApi &fetch(double id) {
    GeodesicSession *session = GeodesicSession::search(id);
    return session->mApi;
  }
};