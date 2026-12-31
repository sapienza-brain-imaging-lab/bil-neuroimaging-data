#include "matrix.h"
#include "mex.h"

class MexFunctionHelper {
private:
  int numInputs, numOutputs;
  const mxArray **inputs;
  mxArray **outputs;

public:
  MexFunctionHelper(int _numOutputs, mxArray *_outputs[], int _numInputs,
                    const mxArray *_inputs[]) {
    numOutputs = _numOutputs;
    outputs = _outputs;
    numInputs = _numInputs;
    inputs = _inputs;
  }

  void checkArgument(int position, mxClassID type) {
    if (position >= numInputs)
      mexErrMsgIdAndTxt("geodesic:nargin", "Not enough input arguments.");
    if (mxGetClassID(inputs[position]) != type)
      mexErrMsgIdAndTxt("geodesic:nargin",
                        "Invalid argument type at position %d.", position + 1);
  }

  void checkMatrixArgument(int position, mxClassID type) {
    checkArgument(position, type);
    if (mxGetNumberOfDimensions(inputs[position]) != 2)
      mexErrMsgIdAndTxt("geodesic:nargin",
                        "Input argument %d must be a 2-D matrix.",
                        position + 1);
  }

  size_t checkVectorArgument(int position, mxClassID type) {
    checkArgument(position, type);
    if (mxGetNumberOfDimensions(inputs[position]) != 2)
      mexErrMsgIdAndTxt("geodesic:nargin",
                        "Input argument %d must be a vector.", position + 1);
    size_t m = mxGetM(inputs[position]);
    size_t n = mxGetN(inputs[position]);
    if (m > 1 && n > 1)
      mexErrMsgIdAndTxt("geodesic:nargin",
                        "Input argument %d must be a vector.", position + 1);
    return m * n;
  }

  void checkScalarArgument(int position, mxClassID type) {
    checkArgument(position, type);
    if (mxGetNumberOfDimensions(inputs[position]) != 2 ||
        mxGetM(inputs[position]) != 1 || mxGetN(inputs[position]) != 1)
      mexErrMsgIdAndTxt("geodesic:nargin", "Input argument %d must be scalar.",
                        position + 1);
  }

  const char *getStringArgument(int position) {
    checkArgument(position, mxCHAR_CLASS);
    return mxArrayToString(inputs[position]);
  }

  size_t checkTriplets(int position, mxClassID type) {
    checkArgument(position, type);
    if (mxGetNumberOfDimensions(inputs[position]) != 2)
      mexErrMsgIdAndTxt("geodesic:arg",
                        "Argument %d must be specified as an 3-by-N matrix.",
                        position + 1);
    if (mxGetM(inputs[position]) != 3)
      mexErrMsgIdAndTxt("geodesic:arg",
                        "Argument %d must be specified as an 3-by-N matrix.",
                        position + 1);
    return mxGetN(inputs[position]);
  }

  void checkInputs(int n) {
    // Check number of inputs
    if (n > numInputs)
      mexErrMsgIdAndTxt("geodesic:nargout", "Not enough input arguments.");
    if (n < numInputs)
      mexErrMsgIdAndTxt("geodesic:nargout", "Too many input arguments.");
  }

  void checkOutputs(int n) {
    // Check number of outputs
    if (n > numOutputs)
      mexErrMsgIdAndTxt("geodesic:nargout", "Not enough output arguments.");
    if (n < numOutputs)
      mexErrMsgIdAndTxt("geodesic:nargout", "Too many output arguments.");
  }

  size_t getUnint32Vector(int position, const unsigned **values) {
    size_t siz = checkVectorArgument(position, mxUINT32_CLASS);
    *values = mxGetUint32s(inputs[position]);
    return siz;
  }

  unsigned getUint32Scalar(int position) {
    checkScalarArgument(position, mxUINT32_CLASS);
    return *mxGetUint32s(inputs[position]);
  }

  double getDoubleScalar(int position) {
    checkScalarArgument(position, mxDOUBLE_CLASS);
    return *mxGetDoubles(inputs[position]);
  }

  void returnUint32Scalar(unsigned value) {
    outputs[0] = mxCreateNumericMatrix(1, 1, mxUINT32_CLASS, mxREAL);
    mxUint32 *ptr = mxGetUint32s(outputs[0]);
    *ptr = value;
  }

  void returnDoubleScalar(double value) {
    outputs[0] = mxCreateNumericMatrix(1, 1, mxDOUBLE_CLASS, mxREAL);
    mxDouble *ptr = mxGetDoubles(outputs[0]);
    *ptr = value;
  }

  double *returnDoubleMatrix(size_t m, size_t n) {
    outputs[0] = mxCreateNumericMatrix(m, n, mxDOUBLE_CLASS, mxREAL);
    return mxGetDoubles(outputs[0]);
  }
};
