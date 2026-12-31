classdef (HandleCompatible) AffineTransform < ni.space.volume.VolumeTransform
	%AFFINE       An affine transformation

	properties (Access = public)
		finalDataSpace     ni.types.DataSpace = ni.types.DataSpace.Unknown
	end

	properties (Access = public, Dependent, AbortSet)
		translation(1,3)	double {mustBeReal, mustBeFinite}
		rotation(1,3)		double {mustBeReal, mustBeGreaterThan(rotation,-360), mustBeLessThanOrEqual(rotation,360)}
		scaling(1,3)		double {mustBeReal, mustBeFinite, mustBePositive}
		flip(1,1)			logical
		shear(1,3)			double {mustBeReal, mustBeFinite}
		matrix(4,4)			double {mustBeReal, mustBeFinite}
	end

	properties (Access = private)
		internalTranslation = [0 0 0];
		internalRotation    = [0 0 0];
		internalScaling     = [1 1 1];
		internalShear       = [0 0 0];
		internalMatrix      = eye(4);
	end

	properties (Constant, Hidden)
		Identity = ni.space.volume.AffineTransform
		Flip     = flippedTransform()
	end

	methods
		function A = AffineTransform (val)
			if nargin == 1 && isnumeric(val) && isequal(size(val), [4 4])
				A.matrix = val;
			elseif nargin == 1 && isa(val, 'ni.space.volume.Volume')
				A = setMatrix(A, val.matrix);
			elseif nargin == 1 && isa(val, 'ni.space.volume.AffineTransform')
				A = val;
			end
		end

		function t = get.translation (A)
			t = A.internalTranslation;
		end

		function r = get.rotation (A)
			r = A.internalRotation;
		end

		function s = get.scaling (A)
			s = abs(A.internalScaling);
		end

		function f = get.flip (A)
			f = A.internalScaling(1) < 0;
		end

		function s = get.shear(A)
			s = A.internalShear;
		end

		function m = get.matrix(A)
			m = A.internalMatrix;
		end

		function A = set.translation (A, t)
			A.internalTranslation = t;
			A = computeMatrix(A);
		end

		function A = set.rotation (A, r)
			A.internalRotation = r;
			A = computeMatrix(A);
		end

		function A = set.scaling (A, s)
			A.internalScaling = s.* sign(A.internalScaling);
			A = computeMatrix(A);
		end

		function A = set.flip (A, f)
			if f
				A.internalScaling(1) = -abs(A.internalScaling(1));
			else
				A.internalScaling(1) = abs(A.internalScaling(1));
			end
			A = computeMatrix(A);
		end

		function A = set.shear (A, s)
			A.internalShear = s;
			A = computeMatrix(A);
		end

		function A = set.matrix (A, m)
			A = setMatrix(A, m);
		end

		function flag = logical (A)
			flag = A ~= ni.space.volume.AffineTransform.Identity;
		end

		function A = uplus (A)
		end

		function A = uminus (A)
			A = invert(A);
		end

		function T = plus (T1, T2)
			T = combine(T1, T2);
		end

		function T = minus (T1, T2)
			T = combineInverse(T1, T2);
		end

		function A = invert (A)
			for i=1:numel(A)
				A(i) = setMatrix(A(i), inv(A(i).internalMatrix));
				init = A(i).initialDataSpace;
				A(i).initialDataSpace = A(i).finalDataSpace;
				A(i).finalDataSpace   = init;
			end
		end

		function flag = isrigid (A)
			flag = dof(A) <= 6;
		end

		function flag = hasshear (A)
			flag = dof(A) == 12;
		end

		function flag = dof (A)
			hasTranslation = any(cat(1, A.internalTranslation), 2);
			hasRotation    = any(cat(1, A.internalRotation), 2);
			hasScaling     = any(cat(1, A.internalScaling) ~= 1, 2);
			hasShear       = any(cat(1, A.internalShear), 2);
			flag = zeros(size(A));
			flag(hasTranslation) =  3;
			flag(hasRotation)    =  6;
			flag(hasScaling)     =  9;
			flag(hasShear)       = 12;
		end
	end

	methods (Access = protected)
		function e = compareObjects (S1, S2)
			e = squeeze(all(all(cat(3,S1.matrix) == cat(3,S2.matrix), 1), 2));
		end

		function coord = applyTransform2Coords (this, coord, factor)
			if factor == 1
				mat = this.internalMatrix;
			else
				mat = expm(logm(this.internalMatrix) * factor);
			end
			coord = (mat(1:3,:) * [coord, ones(size(coord,1),1)]')';
		end
	end

	methods (Access = private)
		function A = setMatrix (A, mat)
			A.internalMatrix = mat;
			A = computeParameters(A);
		end

		function A = computeMatrix (A)
			A.internalMatrix = params2matrix(A.internalTranslation, A.internalRotation ./ 180 .* pi, A.internalScaling, A.internalShear);
		end

		function A = computeParameters (A)
			[A.internalTranslation, A.internalRotation, A.internalScaling, A.internalShear] = matrix2params(A.internalMatrix);
			A.internalRotation = A.internalRotation .* 180 ./ pi;
		end

		function T1 = combine (T1, T2)
			arguments
				T1		ni.space.volume.AffineTransform
				T2		ni.space.volume.AffineTransform
			end

			if isscalar(T2)
				T2 = repmat(T2, size(T1));
			elseif isscalar(T1)
				T1 = repmat(T1, size(T2));
			elseif ~isequal(size(T1), size(T2))
				error('Matrix dimensions must agree.');
			end
			for i=1:numel(T1)
				T1(i) = setMatrix(T1(i), T2(i).internalMatrix * T1(i).internalMatrix);
				T1(i).finalDataSpace = T2(i).finalDataSpace;
			end
		end

		function T1 = combineInverse (T1, T2)
			arguments
				T1		ni.space.volume.AffineTransform
				T2		ni.space.volume.AffineTransform
			end

			if isscalar(T2)
				T2 = repmat(T2, size(T1));
			elseif isscalar(T1)
				T1 = repmat(T1, size(T2));
			elseif ~isequal(size(T1), size(T2))
				error('Matrix dimensions must agree.');
			end
			for i=1:numel(T1)
				T1(i) = setMatrix(T1(i), T2(i).internalMatrix \ T1(i).internalMatrix);
				T1(i).finalDataSpace = T2(i).initialDataSpace;
			end
		end
	end
end

function M = params2matrix (translation, rotation, scaling, shear)
	T  =   [1	0	0	translation(1);
		0	1	0	translation(2);
		0	0	1	translation(3);
		0	0	0	1];

	R1  =  [1	0					0					0;
		0	cos(rotation(1))	sin(rotation(1))	0;
		0	-sin(rotation(1))	cos(rotation(1))	0;
		0	0					0					1];

	R2  =  [cos(rotation(2))	0	sin(rotation(2))	0;
		0					1	0					0;
		-sin(rotation(2))	0	cos(rotation(2))	0;
		0					0	0					1];

	R3  =  [cos(rotation(3))	sin(rotation(3))	0	0;
		-sin(rotation(3))	cos(rotation(3))	0	0;
		0					0					1	0;
		0					0					0	1];

	Z   =  [scaling(1)	0			0			0;
		0			scaling(2)	0			0;
		0			0			scaling(3)	0;
		0			0			0			1];

	S   =  [1	shear(1)	shear(2)	0;
		0	1			shear(3)	0;
		0	0			1			0;
		0	0			0			1];

	M = T * (R1*R2*R3) * Z * S;
end

function [translation, rotation, scaling, shear] = matrix2params (M)

	% Translations and zooms
	R           = M(1:3,1:3);
	C           = chol(R'*R);
	translation = M(1:3,4)';
	scaling     = diag(C)';
	if det(R) <0	% Fix for -ve determinants
		scaling(1) = -scaling(1);
	end

	% Shears
	C         = diag(diag(C))\C;
	shear     = C([4 7 8]);
	R0        = params2matrix([0 0 0], [0 0 0], scaling, shear);
	R0        = R0(1:3,1:3);
	R1        = R/R0;

	% Rotations
	rotation    = [0 0 0];
	rotation(2) = asin(rang(R1(1,3)));
	if (abs(rotation(2))-pi/2)^2 < 1e-9
		rotation(1) = 0;
		rotation(3) = atan2(-rang(R1(2,1)), rang(-R1(3,1)/R1(1,3)));
	else
		c           = cos(rotation(2));
		rotation(1) = atan2(rang(R1(2,3)/c), rang(R1(3,3)/c));
		rotation(3) = atan2(rang(R1(1,2)/c), rang(R1(1,1)/c));
	end
end

function a = rang (b)
	a = min(max(b, -1), 1);
end

function A = flippedTransform
	A = ni.space.volume.AffineTransform;
	A.flip = true;
end
