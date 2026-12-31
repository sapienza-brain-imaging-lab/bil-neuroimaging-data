classdef (HandleCompatible) Volume < ni.space.Geometry
	properties (GetAccess = public, SetAccess = private, Dependent)
		numVoxels(1,:)		double {mustBeInteger, mustBeFinite, mustBePositive}
	end
	
	properties (Access = public)
		dataSpace(1,1)		ni.types.DataSpace = ni.types.DataSpace.Unknown
	end
	
	properties (Access = public, Dependent)
		voxelSize(1,:)		double {mustBeReal, mustBeFinite, mustBePositive}
		center(1,3)			double {mustBeReal, mustBeFinite}
		orientation(1,1)	string
		angle(1,3)			double {mustBeReal, mustBeGreaterThan(angle, -360), mustBeLessThanOrEqual(angle, 360)}
		flipped(1,1)		logical
		origin(1,3)			double {mustBeReal, mustBeFinite}
		boundingBox(2,3)	double {mustBeReal, mustBeFinite}
		matrix(4,4)			double {mustBeReal, mustBeFinite}
	end
	
	properties (GetAccess = protected, SetAccess = private)
		internalNumVoxels	= [181 217 181]
		internalVoxelSize   = [1 1 1]
		internalAngle       = [0 0 0]
		internalOrigin      = [91 127 73]
		internalCenter      = [0 -18 18]
		internalBoundingBox = [-90 -126 -72; 90 90 108]
		internalMatrix      = [1 0 0 -91; 0 1 0 -127; 0 0 1 -73; 0 0 0 1]
	end
	
	methods
		function this = Volume (numVoxels)
			isCopy = false;
			if nargin == 0
				numVoxels = [181 217 181];
			elseif isa(numVoxels, 'ni.space.volume.Volume')
				isCopy = true;
				V = numVoxels;
				numVoxels = cat(1, V.internalNumVoxels);
			end
			this = this@ni.space.Geometry(prod(numVoxels));
			if isCopy
				this = V;
			else
				this = setNumVoxels(this, numVoxels);
				this = setCenter(this, this.internalCenter);
			end
		end

		function dim = brainModel (this)
			dim = ni.types.dimensions.BrainModel;
			dim.structure = ni.types.structures.VoxelSet;
			dim = repmat(dim, size(this));
			for i=1:numel(this)
				if isa(this(i), 'ni.space.volume.Subvolume')
					dim(i).volume = volume(this(i));
					dim(i).structure.voxelList = this(i).voxelList;
				else
					dim(i).volume = this(i);
					dim(i).structure.voxelList = 1:this(i).numNodes;
				end
			end
		end

		function n = get.numVoxels (this)
			n = getNumVoxels(this);
		end

		function v = get.voxelSize (this)
			v = getVoxelSize(this);
		end
		
		function this = set.voxelSize (this, v)
			this = setVoxelSize(this, v);
		end
		
		function c = get.center (this)
			c = this.internalCenter;
		end
		
		function this = set.center (this, c)
			this = setCenter(this, c);
		end
		
		function v = get.angle (this)
			v = this.internalAngle / pi * 180;
		end
		
		function this = set.angle (this, v)
			this = setAngle(this, v * pi / 180);
		end
		
		function v = get.orientation (this)
			v = getOrientation(this);
		end
		
		function this = set.orientation (this, v)
			this = setOrientation(this, v);
		end
		
		function v = get.flipped (this)
			v = this.internalVoxelSize(1) < 0;
		end
		
		function this = set.flipped (this, v)
			if v ~= this.flipped
				this = flip(this);
			end
		end
		
		function  v = get.origin (this)
			v = this.internalOrigin;
		end
		
		function this = set.origin (this, v)
			this = setOrigin(this, v);
		end
		
		function b = get.boundingBox (this)
			b = this.internalBoundingBox;
		end
		
		function this = set.boundingBox (this, b)
			this = setBoundingBox(this, [min(b); max(b)]);
		end
		
		function v = get.matrix (this)
			v = this.internalMatrix;
		end
		
		function this = set.matrix (this, v)
			this = setMatrix(this, v);
		end
	end
	
	methods (Access = public, Sealed)
		function this = flip (this)
			for i=1:numel(this)
				this(i) = setMatrix(this(i), this(i).internalMatrix * [-1 0 0 (this(i).internalNumVoxels(1)+1); 0 1 0 0; 0 0 1 0; 0 0 0 1]);
			end
		end
		
		function this = plus (this, T)
			this = transform(this, T);
		end
		
		function res = minus (this, T)
			if isa(T, 'ni.space.volume.Volume')
				res = computeTransformation(T, this);
			else
				res = inverseTransform(this, T);
			end
		end
		
		function mm = apply (this, vox)
			arguments
				this		ni.space.volume.Volume
				vox		double {mustBeInteger, mustBePositive}
			end
			
			siz = size(vox);
			isCoord = siz(end) == 3;
			if isCoord
				siz(end) = [];
				vox = reshape(vox, [], 3);
				vox = [vox, ones(size(vox,1),1)]';
			else
				idx = vox;
			end
			mm = zeros(prod(siz), 3, numel(this));
			for i=1:numel(this)
				if ~isCoord
					vox = getVoxCoord(this(i), idx);
				end
				mm(:,:,i) = (this(i).internalMatrix(1:3,:) * vox)';
			end
			mm = reshape(mm, [siz, 3, size(this)]);
		end
		
		function vox = applyInverse (this, mm)
			arguments
				this	ni.space.volume.Volume
				mm		double {mustBeReal, mustBeFinite, mustBeCoordinates(mm)}
			end
			
			siz = size(mm);
			mm	= reshape(mm, [], 3);
			mm  = [mm, ones(size(mm,1),1)]';
			vox = zeros(size(mm,2), 4, numel(this));
			for i=1:numel(this)
				vox(:,:,i) = (this(i).internalMatrix \ mm)';
			end
			vox = reshape(vox(:,1:3,:), [siz, size(this)]);
		end

		function this = transform (this, T)
			arguments
				this	ni.space.volume.Volume
				T		ni.space.volume.AffineTransform
			end

			if isscalar(T)
				T = repmat(T, size(this));
			elseif isscalar(this)
				this = repmat(this, size(T));
			elseif ~isequal(size(this), size(T))
				error('Matrix dimensions must agree.');
			end
			for i=1:numel(this)
				this(i) = applyTransform(this(i), T(i));
			end
		end

		function this = inverseTransform (this, T)
			arguments
				this	ni.space.volume.Volume
				T		ni.space.volume.AffineTransform
			end

			if isscalar(T)
				T = repmat(T, size(this));
			elseif isscalar(this)
				this = repmat(this, size(T));
			elseif ~isequal(size(this), size(T))
				error('Matrix dimensions must agree.');
			end
			for i=1:numel(this)
				this(i) = applyInverseTransform(this(i), T(i));
			end
		end

		function T = computeTransformation (this, Vfinal)
			arguments
				this		ni.space.volume.Volume
				Vfinal	ni.space.volume.Volume
			end

			T = bsxfun(@bsxTransform, this, Vfinal);

			function T = bsxTransform (this, Vfinal)
				if isscalar(Vfinal)
					Vfinal = repmat(Vfinal, size(this));
				elseif isscalar(this)
					this = repmat(this, size(Vfinal));
				end
				T = repmat(ni.space.volume.AffineTransform, size(this));
				for i=1:numel(this)
					T(i) = computeTransform(this(i), Vfinal(i));
				end
			end
		end
		
		function that = subvolume (this, idx)
			%subvolume           Extract subvolume
			%
			%  Y = SUBVOLUME(X, IDX1, IDX2, ...) creates an array Y of
			%  sub-volumes from volume X, one for each set of voxel indices
			%  given in the vectors IDX1, IDX2, etc.

			arguments
				this(1,1)		ni.space.volume.Volume
			end
			
			arguments (Repeating)
				idx(1,:)	double {mustBeInteger, mustBePositive}
			end
			
			[this, idx{:}] = crop(this, idx{:});
			that = ni.space.volume.Subvolume.empty;
			for i=1:length(idx)
				that(i) = ni.space.volume.Subvolume(this, idx{i});
			end
		end

		function [l1, l2] = boundingLines (this)
			v = [0.5, 0.5, 0.5, 1; this.internalNumVoxels+0.5, 1];
			v = v * this.internalMatrix(1:3,1:4)';
			v = [v([1,2,1,2,1,2,1,2],1), ...
				v([1,1,2,2,1,1,2,2],2), ...
				v([1,1,1,1,2,2,2,2],3)];
			e = [1 2; 1 3; 1 5; 2 4; 2 6; 3 4; 3 7; 4 8; 5 6; 5 7; 6 8; 7 8];

			l1 = v(e(:,1),:);
			l2 = v(e(:,2),:);
		end
		
		function V = slice (this, arg)
			arguments
				this(1,1)	ni.space.volume.Volume
				arg.?ni.space.volume.Slice
			end

			arg = namedargs2cell(arg);
			S = ni.space.volume.Slice(arg{:});
			V = apply(S, this);
		end
	end
	
	methods (Access = public)
		function [that, varargout] = crop (this, idx)
			%CROP           Extract subvolume
			%
			%  Y = CROP(X, IDX) creates a volume Y from volume X which
			%  is as small as possible to contain all voxels whose indices
			%  are given in the vector IDX.
			%
			%  [Y, IDX] = CROP(...) also returns the indices in Y
			%  corresponding to the given indices in X.

			arguments
				this(1,1)		ni.space.volume.Volume
			end
			
			arguments (Repeating)
				idx(1,:)	double {mustBeInteger, mustBePositive}
			end
			cellfun(@(x)mustBeLessThanOrEqual(x, this.numNodes), idx);
			
			msk = false(this.internalNumVoxels);
			for i=1:length(idx)
				msk(idx{i}) = true;
			end
			r		= any(msk,[2,3]);
			c		= any(msk,[1,3]);
			s		= any(msk,[1,2]);
			first	= [find(r,1), find(c,1), find(s,1)] - 1;
			last	= [find(r,1,'last'), find(c,1,'last'), find(s,1,'last')];
			if isempty(last) || isempty(first)
				error('The volume resulting from a crop operation is empty.');
			end
			
			that = ni.space.volume.Volume(last - first);
			that.matrix = this.matrix;
			that.matrix(1:3,4) = that.internalMatrix(1:3,:) * [first, 1]';
			
			if nargout > 1
				for i=1:length(idx)
					[x,y,z] = ind2sub(this.internalNumVoxels, idx{i});
					x = x - first(1);
					y = y - first(2);
					z = z - first(3);
					idx{i} = sub2ind(that.internalNumVoxels, x, y, z);
				end
				varargout = idx;
			end
		end
	end

	methods (Access = protected)
		function num = getNumVoxels (this)
			num = this.internalNumVoxels;
		end

		function v = getVoxelSize (this)
			v = abs(this.internalVoxelSize);
		end

		function str = getOrientation (this)
			mat = abs(this.internalMatrix(1:3,1:3)) > 1e-5;
			if any(sum(mat) > 1)
				str = "oblique";
			elseif mat(1,3)
				str = "sagittal";
			elseif mat(2,3)
				str = "coronal";
			else
				str = "transverse";
			end
		end

		function this = setNumVoxels (this, d)
			arguments
				this(1,1)	ni.space.volume.Volume
				d(1,3)
			end

			this.internalNumVoxels = d;
		end
		
		function this = setCenter (this, c)
			this.internalCenter = c;
			this.internalMatrix(1:3,4) = c';
			this.internalMatrix(1:3,4) = this.internalMatrix(1:3,:) * [(-this.internalNumVoxels/2-0.5)'; 1];
			this = computeBoundingBox(this);
			this = computeOrigin(this);
		end
		
		function this = setBoundingBox (this, v)
			if strcmp(this.orientation, 'oblique')
				error('brain:space:volume:set:bboxOblique', 'The bounding box can not be specified for oblique orientations.');
			end
			c =[v(1,1) v(1,2) v(1,3) 1
				v(1,1) v(1,2) v(2,3) 1
				v(1,1) v(2,2) v(1,3) 1
				v(1,1) v(2,2) v(2,3) 1
				v(2,1) v(1,2) v(1,3) 1
				v(2,1) v(1,2) v(2,3) 1
				v(2,1) v(2,2) v(1,3) 1
				v(2,1) v(2,2) v(2,3) 1]';
			d = this.internalMatrix \ c;
			[~,idx] = sort(d(1,:));	e(1,idx) = [0 0 0 0 1 1 1 1];
			[~,idx] = sort(d(2,:));	e(2,idx) = [0 0 0 0 1 1 1 1];
			[~,idx] = sort(d(3,:));	e(3,idx) = [0 0 0 0 1 1 1 1];
			e = e(any(abs(diff(d,1,2)) > 1e-3,2),:);
			v = [c(1:3, find(all(e==0),1)), c(1:3, find(all(e),1))];
			this.internalMatrix(1:3,4) = v(:,1);
			this.internalMatrix(:,4) = this.internalMatrix * [-1 -1 -1 1]';
			newdim = this.internalMatrix \ [v(:,2); 1];
			this = setNumVoxels(this, ceil(round((newdim(1:3)'-0.5) * 100)/100));
			this = computeCenter(this);
			this = computeOrigin(this);
			this.internalBoundingBox = v';
		end
		
		function this = setMatrix (this, v)
			this.internalMatrix = v;
			this = computeCenter(this);
			this = computeBoundingBox(this);
			this = computeVoxelSize(this);
			this = computeAngle(this);
			this = computeOrigin(this);
		end
		
		function this = setVoxelSize (this, v)
			arguments
				this(1,1)	ni.space.volume.Volume
				v(1,3)
			end
			
			this.internalVoxelSize = sign(this.internalVoxelSize) .* v(1:3);
			this = computeMatrix(this);
		end
		
		function this = setAngle (this, v)
			this.internalAngle = v;
			this = computeMatrix(this);
		end

		function this = setOrientation (this, orientation)
			arguments
				this(1,1)			ni.space.volume.Volume
				orientation(1,1)	string {mustBeMember(orientation, ["x","sagittal","y","coronal","z","transverse"])}
			end

			switch orientation
				case {"x", "sagittal"}
					this.angle = [-90 90 0];
				case {"y", "coronal"}
					this.angle = [-90 0 0];
				case {"z", "transverse"}
					this.angle = [0 0 0];
				otherwise
					error('brain:space:volume:set:orientation', 'Invalid orientation string.');
			end
		end
		
		function this = setOrigin (this, v)
			this.internalMatrix(1:3,4) = this.internalMatrix(1:3,4) - this.internalMatrix(1:3,:) * [v(:); 1];
			this = computeCenter(this);
			this = computeBoundingBox(this);
		end
		
		function this = computeCenter (this)
			this.internalCenter = (this.internalMatrix(1:3,:) * [(this.internalNumVoxels/2+0.5)'; 1])';
		end
		
		function this = computeBoundingBox (this)
			v = [1, 1, 1; this.internalNumVoxels];
			c = [v(1,1) v(1,2) v(1,3) 1
				v(1,1) v(1,2) v(2,3) 1
				v(1,1) v(2,2) v(1,3) 1
				v(1,1) v(2,2) v(2,3) 1
				v(2,1) v(1,2) v(1,3) 1
				v(2,1) v(1,2) v(2,3) 1
				v(2,1) v(2,2) v(1,3) 1
				v(2,1) v(2,2) v(2,3) 1]';
			v = (this.internalMatrix(1:3,1:4) * c)';
			this.internalBoundingBox = [min(v); max(v)];
		end
		
		function this = computeVoxelSize (this)
			R = this.internalMatrix(1:3,1:3);
			C = chol(R'*R);
			this.internalVoxelSize = diag(C)';
			if det(R) < 0	% Fix for -ve determinants
				this.internalVoxelSize(1) = -this.internalVoxelSize(1);
			end
		end
		
		function this = computeAngle (this)
			R = this.internalMatrix(1:3,1:3) / diag(this.internalVoxelSize);
			this.internalAngle(2) = asin(rang(R(1,3)));
			if (abs(this.internalAngle(2)) - pi/2)^2 < 1e-9
				this.internalAngle(1) = 0;
				this.internalAngle(3) = atan2(-rang(R(2,1)), rang(-R(3,1)/R(1,3)));
			else
				c = cos(this.internalAngle(2));
				this.internalAngle(1) = atan2(rang(R(2,3)/c), rang(R(3,3)/c));
				this.internalAngle(3) = atan2(rang(R(1,2)/c), rang(R(1,1)/c));
			end
		end
		
		function this = computeOrigin (this)
			this.internalOrigin = this.internalMatrix \ [0 0 0 1]';
			this.internalOrigin = this.internalOrigin(1:3)';
		end
		
		function this = computeMatrix (this)
			R1  =  [1    0      0          0;
				0    cos(this.internalAngle(1))  sin(this.internalAngle(1))  0;
				0   -sin(this.internalAngle(1))  cos(this.internalAngle(1))  0;
				0    0      0          1];
			R2  =  [cos(this.internalAngle(2))  0    sin(this.internalAngle(2))  0;
				0          1    0      0;
				-sin(this.internalAngle(2))  0    cos(this.internalAngle(2))  0;
				0          0    0          1];
			R3  =  [cos(this.internalAngle(3))   sin(this.internalAngle(3))   0  0;
				-sin(this.internalAngle(3))   cos(this.internalAngle(3))   0  0;
				0           0           1  0;
				0           0       0  1];
			Z   =  [this.internalVoxelSize(1)    0       0       0;
				0       this.internalVoxelSize(2)    0       0;
				0       0       this.internalVoxelSize(3)    0;
				0       0       0       1];
			this.internalMatrix = R1*R2*R3*Z;
			this = setOrigin(this, this.internalOrigin);
		end
		
		function this = applyTransform (this, T)
			this.internalMatrix = T.matrix * this.internalMatrix;
			this.dataSpace = T.finalDataSpace;
		end
		
		function this = applyInverseTransform (this, T)
			this.internalMatrix = T.matrix \ this.internalMatrix;
			this.dataSpace = T.initialDataSpace;
		end
		
		function T = computeTransform (this, Vfinal)
			T = ni.space.volume.AffineTransform;
			T.matrix = Vfinal.internalMatrix / Vinitial.internalMatrix;
			T.initialDataSpace = Vinitial.dataSpace;
			T.finalDataSpace = this.dataSpace;
		end
		
		function vox = getVoxCoord (this, idx)
			[x,y,z] = ind2sub(this.internalNumVoxels, idx(:));
			vox = [x, y, z, ones(length(x),1)]';
		end
		
		function x = getComparable (this)
			% Matrices may differ by rounding errors, e.g. when read from files.
			% Use a power of 2, or sizes such as 1.71875 would be halfway
			mat = round(reshape(cat(3, this.internalMatrix), 16, [])' * 2^13);
			x = [cat(1, this.internalNumVoxels), double([this.dataSpace])', mat];
			x(:,end+1) = 0;
		end
		
		function mm = computeLocation (this, idx)
			mm = (this.internalMatrix(1:3,:) * getVoxCoord(this, idx))';
		end

		function d = computeDistanceBetween (this, xyz)
			xyz = computeLocation(this, xyz);
			xyz = reshape(xyz, [], 1, 3);
			xyz2 = reshape(xyz, 1, [], 3);
			d = sqrt(sum((xyz-xyz2).^2,3));
			d = d(tril(true(size(d)),-1));
			d = d(:)';    % force to a row vector, even if empty
		end

		function d = computeDistance (this, xyz1, xyz2)
			xyz1 = computeLocation(this, xyz1);
			xyz2 = computeLocation(this, xyz2);
			xyz1 = reshape(xyz1, [], 1, 3);
			xyz2 = reshape(xyz2, 1, [], 3);
			d = sqrt(sum((xyz1-xyz2).^2,3));
		end
		
		function edge = computeEdges (this, idx)
			if isempty(idx)
				edge = computeEdges@ni.space.Geometry(this, idx);
				return;
			end
			
			dst		= neighborIndex(this, idx);
			src		= repmat(idx, size(dst,1), 1);
			ex		= ~isnan(dst);
			edge	= [src(ex), dst(ex)];
			
			[~,j]		= min(edge, [], 2);
			edge(j==2,:)= edge(j==2, [2,1]);
			edge		= unique(edge, 'rows');
		end
		
		function flag = isConnected (this, edge)
			flag	= any(neighborIndex(this, edge(:,1)') == edge(:,2)', 1)';
		end
		
		function neigh = computeNeighborMatrix (this, idx)
			%voxelNeighborMatrix       Return node neighborhood matrix
			%
			%  A = voxelNeigbhorMatrix(M), given a n-length vector IDX of voxel
			%  indices, returns a n-by-n sparse matrix of logicals, where
			%  N(i,j) is true if the i-th and the j-th nodes in IDX are neighbors.

			if isempty(idx)
				neigh = computeNeighborMatrix@ni.space.Geometry(this, idx);
				return;
			end
			
			dst		= neighborIndex(this, idx);
			src		= repmat(1:length(idx), size(dst,1), 1);
			[ex,dst]= ismember(dst, idx);
			edge	= [src(ex), dst(ex)];
			neigh	= logical(sparse(edge(:,1), edge(:,2), 1, length(idx), length(idx)));
		end		
		
		function mask = erodeMask (this, mask)
			conndef = connectivity(this);
			mask = imerode(reshape(mask, this.internalNumVoxels), conndef);
		end
		
		function mask = dilateMask (this, mask)
			conndef = connectivity(this);
			mask = imdilate(reshape(mask, this.internalNumVoxels), conndef);
		end
		
		function clu = clusterizeMask (this, mask)
			conndef = connectivity(this);
			clu = bwconncomp(reshape(mask, this.internalNumVoxels), conndef);
			clu = uint32(labelmatrix(clu));
		end
		
		function peak = findPeaks (this, data, ~)
			conndef = connectivity(this);
			peak = imregionalmax(reshape(data, this.internalNumVoxels), conndef);
		end
		
		function [bas, peak] = computeWatershed (this, data, ~, peak)
			% Compute watershed
			conndef = connectivity(this);
			bas	= watershed(reshape(-data, this.internalNumVoxels), conndef);
			bas(data == -Inf) = 0;
			
			% Sort basins by peak
			basId		= bas(peak);
			[basId,idx]	= unique(basId, 'stable');
			peak		= peak(idx);
			[~,bas]		= ismember(bas, basId);
		end
		
		function b = computeBorders (this, data)
			[gx, gy] = gradient(double(reshape(data, this.internalNumVoxels)));
			gx(isnan(gx)) = 0;
			gy(isnan(gy)) = 0;
			b = gx | gy;
		end
		
		function data = smoothData (this, data, mask, fwhm, ~)
			% Compute parameters for spm_conv_vol (from spm_smooth.m)
			s  = fwhm./this.voxelSize;          % voxel anisotropy
			s1 = s/sqrt(8*log(2));              % FWHM -> Gaussian parameter
			n  = size(data,1);
			
			if isempty(which('imgaussfilt3'))
				% Follow the SPM way: code from spm_smooth.m
				x  = round(6*s1(1)); x = -x:x; x = spm_smoothkern(s(1),x,1); x  = x/sum(x);
				y  = round(6*s1(2)); y = -y:y; y = spm_smoothkern(s(2),y,1); y  = y/sum(y);
				z  = round(6*s1(3)); z = -z:z; z = spm_smoothkern(s(3),z,1); z  = z/sum(z);
				i  = (length(x) - 1)/2;
				j  = (length(y) - 1)/2;
				k  = (length(z) - 1)/2;
				
				sdata = zeros(this.internalNumVoxels);
				for r=1:n
					dat = reshape(data(r,:), this.internalNumVoxels);
					spm_conv_vol(dat, sdata, x, y, z, -[i,j,k]);
					data(r,:) = reshape(sdata, 1, []);
				end
			else
				% Divide by the weight of the voxels inside the mask, or
				% the signal would decrease near its borders
				data(:, ~mask) = 0;
				weight = imgaussfilt3(double(reshape(mask, this.internalNumVoxels)), s1);
				for i=1:n
					dat = reshape(data(i,:), this.internalNumVoxels);
					dat = imgaussfilt3(dat, s1) ./ weight;
					data(i,:) = reshape(dat, 1, []);
				end
				data(:, ~mask) = NaN;
			end
		end
	
		function data = preprocessMultipleDataArray (this, data)
			if ismatrix(data)
				data = preprocessMultipleDataArray@ni.space.Geometry(this, data);
				expandedFormat(false);
			else
				s = [size(data), 1, 1, 1];
				assert(all(s(5:end) == 1), "Invalid data dimensions.");
				assert(all(s(1:3) == this.internalNumVoxels), "Invalid data dimensions.");
				expandedFormat(true);
				data = reshape(data, prod(this.internalNumVoxels), [])';
			end
		end
		
		function data = postprocessMultipleDataArray (this, data)
			if expandedFormat()
				data = reshape(data', [this.internalNumVoxels, size(data,1)]);
			end
		end
	end
	
	methods (Access = protected, Sealed)
		function neigh = neighborIndex (this, idx)
			% Indices of the neighbors of each voxel, one column for each
			% voxel in the row vector IDX: NaN if outside the volume
			conn = connectivityType(this);
			num = this.internalNumVoxels;
			[x,y,z] = ind2sub(num, idx);
			xyz = [x; y; z];
			k = [1, cumprod(num)];
			neigh = idx;
			for i=1:conn.dims
				pos = xyz(i,:) + conn.offset(:,i);
				pos(pos < 1 | pos > num(i)) = NaN;
				neigh = neigh + (pos - xyz(i,:)) * k(i);
			end
		end
		
		function matrix = connectivity (this)
			conn = connectivityType(this);
			matrix = conn.connectivity;
		end

		function conn = connectivityType (this)
			% The same for whole volumes and for the subvolumes of CIFTI
			% structures: by default, 18 neighbors in 3d, as in SPM
			if this.internalNumVoxels(3) == 1
				conn = ni.space.volume.VolumeConnectivity.default2d;
			else
				conn = ni.space.volume.VolumeConnectivity.default3d;
			end
		end
	end
end

function mustBeCoordinates (coord)
	siz = size(coord);
	if siz(end) ~= 3
		error("ni:coordinates", "A coordinate list must be a M-by-N-by-...-by-3 array.");
	end
end

function a = rang(b)
	a = min(max(b, -1), 1);
	return;
end

function out = expandedFormat (in)
	persistent format
	if nargin
		format = in;
	else
		out = format;
	end
end
