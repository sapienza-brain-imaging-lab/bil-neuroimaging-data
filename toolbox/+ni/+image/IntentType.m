classdef IntentType
	properties
		code
		label
		parameter
	end
	
	methods
		function I = IntentType (code, label, parameter)
			I.code      = code;
			I.label     = string(label);
			I.parameter = parameter;
		end
	end
	
	enumeration
		NONE                                 (   0, 'None', {})
		CORREL                               (   2, 'Correlation statistic', {'DOF'})
		TTEST                                (   3, 'T-statistic', {'DOF'})
		FTEST                                (   4, 'F-statistic', {'numeratorDOF','denominatorDOF'})
		ZSCORE                               (   5, 'Z-score', {})
		CHISQ                                (   6, 'Chi-squared distribution', {'DOF'})
		BETA                                 (   7, 'Beta distribution', {'a','b'})
		BINOM                                (   8, 'Binomial distribution', {'numberOfTrials','probabilityPerTrial'})
		GAMMA                                (   9, 'Gamma distribution', {'shape','scale'})
		POISSON                              (  10, 'Poisson distribution', {'mean'})
		NORMAL                               (  11, 'Normal distribution', {'mean','standardDeviation'})
		FTEST_NONC                           (  12, 'F-statistic noncentral', {'numeratorDOF','denominatorDOF','numeratorNoncentralityParameter'})
		CHISQ_NONC                           (  13, 'Chi-squared noncentral', {'DOF','noncentralityParameter'})
		LOGISTIC                             (  14, 'Logistic distribution', {'location','scale'})
		LAPLACE                              (  15, 'Laplace distribution', {'location','scale'})
		UNIFORM                              (  16, 'Uniform distribition', {'lowerEnd','upperEnd'})
		TTEST_NONC                           (  17, 'T-statistic noncentral', {'DOF','noncentralityParameter'})
		WEIBULL                              (  18, 'Weibull distribution', {'location','scale','power'})
		CHI                                  (  19, 'Chi distribution', {'DOF'})
		INVGAUSS                             (  20, 'Inverse Gaussian distribution', {'mu','lambda'})
		EXTVAL                               (  21, 'Extreme Value distribution', {'location','scale'})
		PVAL                                 (  22, 'P-value', {})
		LOGPVAL                              (  23, 'Log P-value', {})
		LOG10PVAL                            (  24, 'Log_10 P-value', {})
		
		
		% To signify that the value at each voxel is an estimate
		% of some parameter, set intent_code = ESTIMATE.
		% The name of the parameter may be stored in intent_name.
		ESTIMATE                             (1001, 'Estimate', {})
		
		% To signify that the value at each voxel is an index into
		% some set of labels, set intent_code = LABEL.
		% The filename with the labels may stored in aux_file.
		LABEL                                (1002, 'Label index', {})
		
		% To signify that the value at each voxel is an index into the
		% NeuroNames labels set, set intent_code = NEURONAME.
		NEURONAME                            (1003, 'NeuroNames index', {})
		
		% To store an M x N matrix at each voxel:
		%  - dataset must have a 5th dimension (dim[0]=5 and dim[5]>1)
		%  - intent_code must be GENMATRIX
		%  - dim[5] must be M*N
		%  - intent_p1 must be M (in float format)
		%  - intent_p2 must be N (ditto)
		%  - the matrix values A[i][[j] are stored in row-order:
		%    - A[0][0] A[0][1] ... A[0][N-1]
		%    - A[1][0] A[1][1] ... A[1][N-1]
		%    - etc., until
		%    - A[M-1][0] A[M-1][1] ... A[M-1][N-1]
		GENMATRIX                            (1004, 'General matrix', {'M','N'})
		
		% To store an NxN symmetric matrix at each voxel:
		%  - dataset must have a 5th dimension
		%  - intent_code must be SYMMATRIX
		%  - dim[5] must be N*(N+1)/2
		%  - intent_p1 must be N (in float format)
		%  - the matrix values A[i][[j] are stored in row-order:
		%    - A[0][0]
		%    - A[1][0] A[1][1]
		%    - A[2][0] A[2][1] A[2][2]
		%    - etc.: row-by-row
		SYMMATRIX                            (1005, 'Symmetric matrix', {})
		
		% To signify that the vector value at each voxel is to be taken
		%as a displacement field or vector:
		%  - dataset must have a 5th dimension
		%  - intent_code must be DISPVECT
		%  - dim[5] must be the dimensionality of the displacment
		%    vector (e.g., 3 for spatial displacement, 2 for in-plane)
		DISPVECT                             (1006, 'Displacement vector', {})
		VECTOR                               (1007, 'Vector', {})
		
		% To signify that the vector value at each voxel is really a
		%spatial coordinate (e.g., the nodes of a surface mesh):
		%  - dataset must have a 5th dimension
		%  - intent_code must be POINTSET
		%  - dim[0] = 5
		%  - dim[1] = number of points
		%  - dim[2] = dim[3] = dim[4] = 1
		%  - dim[5] must be the dimensionality of space (e.g., 3 => 3D space).
		%  - intent_name may describe the object these points come from
		%    (e.g., "pial", "gray/white" , "EEG", "MEG").
		POINTSET                             (1008, 'Pointset', {})
		
		% To signify that the vector value at each voxel is really a triple
		%of indexes (e.g., forming a triangle) from a pointset dataset:
		%  - dataset must have a 5th dimension
		%  - intent_code must be TRIANGLE
		%  - dim[0] = 5
		%  - dim[1] = number of triangles
		%  - dim[2] = dim[3] = dim[4] = 1
		%  - dim[5] = 3
		%  - datatype should be an integer type (preferably DT_INT32)
		%  - the data values are indexes (0,1,...) into a pointset dataset.
		TRIANGLE                             (1009, 'Triangle', {})
		
		% To signify that the vector value at each voxel is a quaternion:
		%  - dataset must have a 5th dimension
		%  - intent_code must be QUATERNION
		%  - dim[0] = 5
		%  - dim[5] = 4
		%  - datatype should be a floating point type
		QUATERNION                           (1010, 'Quaternion', {})
		
		% Dimensionless value - no params - although, as in _ESTIMATE
		% the name of the parameter may be stored in intent_name.
		DIMLESS                              (1011, 'Dimensionless', {})
		
		% To signify that the value at each location is from a time series.
		TIME_SERIES                          (2001, 'Time series', {})
		
		% To signify that the value at each location is a node index, from
		% a complete surface dataset.
		NODE_INDEX                           (2002, 'Node index', {})
		
		% To signify that the vector value at each location is an RGB triplet,
		%of whatever type.
		%  - dataset must have a 5th dimension
		%  - dim[0] = 5
		%  - dim[1] = number of nodes
		%  - dim[2] = dim[3] = dim[4] = 1
		%  - dim[5] = 3
		RGB_VECTOR                           (2003, 'RGB triplet', {})
		
		% To signify that the vector value at each location is a 4 valued RGBA
		%vector, of whatever type.
		%  - dataset must have a 5th dimension
		%  - dim[0] = 5
		%  - dim[1] = number of nodes
		%  - dim[2] = dim[3] = dim[4] = 1
		%  - dim[5] = 4
		RGBA_VECTOR                          (2004, 'RGBA vector', {})
		
		% To signify that the value at each location is a shape value, such
		% as the curvature.
		SHAPE                                (2005, 'Shape', {})
		
		%AppliesToMatrixDimension 0: brain models
		%AppliesToMatrixDimension 1: brain models
		CONNECTIVITY_DENSE                   (3001, 'Dense connectivity', {})
		
		%AppliesToMatrixDimension 0: series
		%AppliesToMatrixDimension 1: brain models
		CONNECTIVITY_DENSE_TIME              (3002, 'Dense time series', {})
		
		%AppliesToMatrixDimension 0: parcels
		%AppliesToMatrixDimension 1: parcels
		CONNECTIVITY_PARCELLATED             (3003, 'Parcellated connectivity', {})
		
		%AppliesToMatrixDimension 0: series
		%AppliesToMatrixDimension 1: parcels
		CONNECTIVITY_PARCELLATED_TIME        (3004, 'Parcellated time series', {})
		
		CONNECTIVITY_CONNECTIVITY_TRAJECTORY (3005, 'Trajectory connectivity', {})
		
		%AppliesToMatrixDimension 0: scalars
		%AppliesToMatrixDimension 1: brain models
		CONNECTIVITY_DENSE_SCALARS           (3006, 'Dense scalars', {})
		
		%AppliesToMatrixDimension 0: labels
		%AppliesToMatrixDimension 1: brain models
		CONNECTIVITY_DENSE_LABELS            (3007, 'Dense labels', {})
		
		%AppliesToMatrixDimension 0: scalars
		%AppliesToMatrixDimension 1: parcels
		CONNECTIVITY_PARCELLATED_SCALAR      (3008, 'Parcellated scalars', {})
		
		%AppliesToMatrixDimension 0: brain models
		%AppliesToMatrixDimension 1: parcels
		CONNECTIVITY_PARCELLATED_DENSE       (3009, 'Connectivity from parcels to voxels/nodes', {})
		
		%AppliesToMatrixDimension 0: parcels
		%AppliesToMatrixDimension 1: brain models
		CONNECTIVITY_DENSE_PARCELLATED       (3010, 'Connectivity from voxels/nodes to parcels', {})
		
		%AppliesToMatrixDimension 0: parcels
		%AppliesToMatrixDimension 1: parcels
		%AppliesToMatrixDimension 2: series
		CONNECTIVITY_PARCELLATED_PARCELLATED_SERIES (3012, 'Connectivity between parcels at regular time samples', {})
		
		%AppliesToMatrixDimension 0: parcels
		%AppliesToMatrixDimension 1: parcels
		%AppliesToMatrixDimension 2: scalars
		CONNECTIVITY_PARCELLATED_PARCELLATED_SCALAR (3013, 'Connectivity between parcels under named conditions', {})
	end
	
	properties (Access = private, Constant)
		name = {'CORREL', 'TTEST', 'FTEST', 'ZSCORE', 'CHISQ', 'BETA', 'BINOM', 'GAMMA', 'POISSON', 'NORMAL', 'FTEST_NONC', 'CHISQ_NONC', 'LOGISTIC', 'LAPLACE', 'UNIFORM', 'TTEST_NONC', 'WEIBULL', 'CHI', 'INVGAUSS', 'EXTVAL', 'PVAL', 'LOGPVAL', 'LOG10PVAL', 'ESTIMATE', 'LABEL', 'NEURONAME', 'GENMATRIX', 'SYMMATRIX', 'DISPVECT', 'VECTOR', 'POINTSET', 'TRIANGLE', 'QUATERNION', 'DIMLESS', 'TIME_SERIES', 'NODE_INDEX', 'RGB_VECTOR', 'RGBA_VECTOR', 'SHAPE', 'CONNECTIVITY_DENSE', 'CONNECTIVITY_DENSE_TIME', 'CONNECTIVITY_PARCELLATED', 'CONNECTIVITY_PARCELLATED_TIME', 'CONNECTIVITY_CONNECTIVITY_TRAJECTORY', 'CONNECTIVITY_DENSE_SCALARS', 'CONNECTIVITY_DENSE_LABELS', 'CONNECTIVITY_PARCELLATED_SCALAR', 'CONNECTIVITY_PARCELLATED_DENSE', 'CONNECTIVITY_DENSE_PARCELLATED', 'CONNECTIVITY_PARCELLATED_PARCELLATED_SERIES', 'CONNECTIVITY_PARCELLATED_PARCELLATED_SCALAR', };
		num  = [2:24, 1001:1011, 2001:2005, 3001:3010 3012 3013];
	end
	
	methods
		function code = double (this)
			code = reshape([this.code], size(this));
		end
		
		function flag = eq (this, that)
			flag = eq(double(this), double(that));
		end
		
		function flag = ne (this, that)
			flag = ne(double(this), double(that));
		end
		
		function flag = lt (this, that)
			flag = lt(double(this), double(that));
		end
		
		function flag = le (this, that)
			flag = le(double(this), double(that));
		end
		
		function flag = gt (this, that)
			flag = gt(double(this), double(that));
		end
		
		function flag = ge (this, that)
			flag = ge(double(this), double(that));
		end
	end
	
	methods (Static)
		function intent = get (arg)
			if ~nargin || isempty(arg)
				intent = ni.image.IntentType.NONE;
			elseif ischar(arg) || iscellstr(arg) || isstring(arg)
				intent = ni.image.IntentType(arg);
			elseif isa(arg, 'ni.image.IntentType')
				intent = arg;
			elseif isnumeric(arg)
				intent = repmat(ni.image.IntentType.NONE, size(arg));
				[ex,j] = ismember(arg, ni.image.IntentType.num);
				intent(ex) = ni.image.IntentType(ni.image.IntentType.name(j(ex)));
			else
				warning('Invalid intent type specification.');
				intent = ni.image.IntentType.NONE;
			end
		end
	end
	
end
