#include "geodesic_mex_helper.h"
#include "geodesic_mex_session.h"

// mexFunction is the main entry point and master dispatcher for Matlab and
// GNU/Octave:
void mexFunction(int numOutputs, mxArray *outputs[], int numInputs,
                 const mxArray *inputs[]) {
  MexFunctionHelper mex =
      MexFunctionHelper(numOutputs, outputs, numInputs, inputs);

  /* First argument must be the command code: */
  const char *command = mex.getStringArgument(0);

  if (!strcmp(command,
              "create")) { // id = geodesic_mex('create', vertices, faces)

    mex.checkOutputs(1);
    size_t numVertices = mex.checkTriplets(1, mxDOUBLE_CLASS);
    size_t numFaces = mex.checkTriplets(2, mxUINT32_CLASS);
    double id = GeodesicSession::create(numVertices, mxGetDoubles(inputs[1]),
                                        numFaces, mxGetUint32s(inputs[2]));
    mex.returnDoubleScalar(id);
  } else if (!strcmp(command, "delete")) { // geodesic_mex('delete', id)

    mex.checkOutputs(0);
    GeodesicSession::remove(mex.getDoubleScalar(1));
  } else if (!strcmp(command,
                     "dist")) { // d = geodesic_mex('dist', id, sources)
    mex.checkInputs(3);
    mex.checkOutputs(1);
    GeodesicApi &api = GeodesicSession::fetch(mex.getDoubleScalar(1));
    const unsigned *sources;
    size_t num_sources = mex.getUnint32Vector(2, &sources);
    outputs[0] = api.dist(num_sources, sources);
  } else if (!strcmp(command, "dist2")) { // d = geodesic_mex('dist2', id,
                                          // sources, destinations)
    mex.checkInputs(4);
    mex.checkOutputs(1);
    GeodesicApi &api = GeodesicSession::fetch(mex.getDoubleScalar(1));
    const unsigned *sources, *destinations;
    size_t num_sources = mex.getUnint32Vector(2, &sources);
    size_t num_destinations = mex.getUnint32Vector(3, &destinations);
    outputs[0] =
        api.dist2(num_sources, sources, num_destinations, destinations);
  } else if (!strcmp(command,
                     "propagate")) { // d = geodesic_mex('propagate', id,
                                     // sources, [maxDistance])
    mex.checkOutputs(1);
    GeodesicApi &api = GeodesicSession::fetch(mex.getDoubleScalar(1));
    const unsigned *sources;
    size_t num_sources = mex.getUnint32Vector(2, &sources);
    if (numInputs == 3)
      outputs[0] = api.all(num_sources, sources);
    else {
      mex.checkInputs(4);
      double max_distance = mex.getDoubleScalar(3);
      outputs[0] = api.within(num_sources, sources, max_distance);
    }

  } else {

    mexErrMsgIdAndTxt("geodesic:command",
                      "Invalid command: must be 'create', 'delete', 'dist', "
                      "'dist2', 'all', or 'propagate'.");
  }
}
