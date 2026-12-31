classdef Map < handle & matlab.mixin.Heterogeneous
	properties (GetAccess = public, SetAccess = {?ni.dataset.Map, ?ni.dataset.MapGroup})
		dataset
		group
		row
		name
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		structure			% Brain structure
		space				% Space of the map
		dim					% Dimensions of the data
		isSurface			% True for surface-based data
		isLabel				% True for label data
		label				% Labels
	end

	properties (GetAccess = public, SetAccess = public, Dependent)
		mask				logical % Map mask
		data				{mustBeNumericOrLogical} % Map values
	end

	properties (Access = {?ni.dataset.Map, ?ni.dataset.MapGroup})
		structureIndex
	end

	events (ListenAccess = public, NotifyAccess = private)
		DataChanged
	end

	methods (Access = protected, Static)
		function this = getDefaultScalarElement
			this = ni.dataset.Map;
		end
	end

	methods (Access = {?ni.dataset.Map, ?ni.dataset.MapGroup})
		function this = Map
		end

		function mapChanged (this)
			notify(this, 'DataChanged');
		end
	end

	methods
		function structure = get.structure (this)
			structure = this.group.structureName(this.structureIndex);
		end

		function space = get.space (this)
			space = getSpace(this);
		end

		function dim = get.dim (this)
			dim = getDim(this);
		end

		function s = get.isSurface (this)
			s = getIsSurface(this);
		end

		function l = get.isLabel (this)
			l = isLabel(this.dataset.rows); %#ok<CPROP>
		end

		function l = get.label (this)
			if isLabel(this.dataset.rows) %#ok<CPROP>
				l = this.dataset.rows.map(this.row).label;
			else
				l = ni.types.Label.empty;
			end
		end

		function mask = get.mask (this)
			mask = getMask(this);
		end

		function set.mask (this, mask)
			setMask(this, mask);
		end

		function data = get.data (this)
			data = this.group.data{this.structureIndex};
			data(this.group.mapIndex{this.structureIndex}) = this.dataset.data(this.row, this.group.datasetIndex{this.structureIndex});
		end

		function set.data (this, data)
			assert(isequal(size(data), this.group.dim{this.structureIndex}), 'Matrix dimensions must agree.');
			this.dataset.data(this.row, this.group.datasetIndex{this.structureIndex}) = data(this.group.mapIndex{this.structureIndex});
		end

		function data = getData (this, arg)
			arguments
				this(1,:)		ni.dataset.Map
			end

			arguments (Repeating)
				arg
			end

			[groups, groupIdx, dims] = getGroups(this);
			data = NaN(length(this), prod(dims));
			for i=1:length(groups)
				subset = this(groupIdx==i);
				data(groupIdx==i, groups(i).mapIndex{subset(1).structureIndex}) = groups(i).dataset.data([subset.row], groups(i).datasetIndex{subset(1).structureIndex});
			end
			if nargin == 1
				data = reshape(data', [dims, length(this)]);
			elseif nargin > 2 || isvector(arg{1})
				data = data(:, arg{:});
			else
				xyz = [arg{1}, ones(size(arg{1},1),3)];
				xyz = xyz(:, 1:length(dims));
				dat = NaN(size(data,1), size(xyz,1));
				ex  = all(xyz >= 1 & xyz <= dims, 2);
				xyz = num2cell(xyz(ex,:), 1);
				xyz = sub2ind([dims, 1], xyz{1:length(dims)});
				dat(:,ex) = data(:, xyz);
				data = dat;
			end
		end

		function xyz = getLocation (this)
			xyz = getLocation(this.space);
		end

		function M = affine(this, params)
			%AFFINE         Affine registration to MNI space using mutual information
			%
			% M = affine(map, samp=4, fwhm=20, regtype="mni")
			% map     - map object to register
			% samp    - distance between sample points (mm).  Small values are
			%           better, but things run more slowly.
			% fwhm    - smoothness estimate for computing a fudge factor.  Estimate
			%           is a full width at half maximum of a Gaussian (in mm).
			% regtype - regularisation type
			%           'mni'     - registration of European brains with MNI space
			%           'eastern' - registration of East Asian brains with MNI space
			%           'rigid'   - rigid(ish)-body registration
			%           'subj'    - inter-subject registration
			%           'none'    - no regularisation
			% M       - 4-by-4 transformation matrix
			%
			% Code modified from spm_maff8.m in SPM12
			% Copyright (C) 2008-2018 Wellcome Trust Centre for Neuroimaging
			% John Ashburner
			% $Id: spm_maff8.m 7377 2018-07-23 13:56:24Z guillaume $

			arguments
				this(1,1)			ni.dataset.Map
				params.samp(1,1)	double {mustBeReal, mustBePositive, mustBeFinite} = 4
				params.fwhm(1,1)	double {mustBeReal, mustBePositive, mustBeFinite} = 20
				params.regtype(1,1)	string {mustBeMember(params.regtype, ["mni","eastern","rigid","subj","none"])} = "mni"
			end

			if this.isSurface
				error('Affine registration to MNI space is only possible for volume-based maps.');
			end
			[buf,MG,x,ff] = loadbuf(this, params.samp, params.fwhm);
			M = affreg(buf, MG, x, ff, [], char(params.regtype));
		end

		function D = getDataset (this)
			arguments
				this(1,:)		ni.dataset.Map
			end			

			[groups, groupIdx, dims] = getGroups(this);
			D = ni.dataset.Dataset.empty;
			for i=1:length(groups)
				subset = this(groupIdx==i);
				D(i) = extract(groups(i).dataset, ...
					'Rows',		[subset.row], ...
					'Columns',	groups(i).datasetIndex{subset(1).structureIndex});
			end
			D = concat(D);
		end
	end

	methods (Access = protected)
		function space = getSpace (this)
			space = this.group.space{this.structureIndex};
		end

		function dim = getDim (this)
			dim = this.group.dim{this.structureIndex};
		end

		function s = getIsSurface (this)
			s = this.group.isSurface(this.structureIndex);
		end

		function mask = getMask (this)
			mask = this.group.mask{this.structureIndex};
			mask(this.group.mapIndex{this.structureIndex}) = this.dataset.mask(this.group.datasetIndex{this.structureIndex});
		end

		function setMask (this, mask)
			assert(isequal(size(mask), this.group.dim{this.structureIndex}), 'Matrix dimensions must agree.');
			this.dataset.mask(this.group.datasetIndex{this.structureIndex}) = mask(this.group.mapIndex{this.structureIndex});
		end
	end

	methods (Access = public, Sealed)
		function [varargout] = erode (this, mask)
			% ERODE    Erode the map mask

			arguments
				this(1,1)		ni.dataset.Map
				mask(:,:,:)		logical = []
			end

			if isempty(mask)
				mask = this.mask;
			else
				assert(isequal(size(mask), size(this.mask)), 'Matrix dimensions must agree.');
			end

			msk = erode(this.space, mask);
			if nargout
				varargout = {msk};
			else
				this.mask = msk;
			end
		end

		function [varargout] = dilate (this, mask)
			% MASK    Dilate the map mask

			arguments
				this(1,1)		ni.dataset.Map
				mask(:,:,:)		logical = []
			end

			if isempty(mask)
				mask = this.mask;
			else
				assert(isequal(size(mask), size(this.mask)), 'Matrix dimensions must agree.');
			end

			msk = dilate(this.space, mask);
			if nargout
				varargout = {msk};
			else
				this.mask = msk;
			end
		end

		function [clu, peak] = clusterize (this)
			%CLUSTERIZE      Clusterize a map
			%
			% CLU = CLUSTERIZE(MAP) find connected components (clusters) in
			% the map MAP.
			%
			% CLU will be an array of integers the same size as MAP data.
			% The elements of CLU are integer values greater than or equal to 0.
			% The elements labeled 0 mark NaN data values. The elements labeled 1
			% make up one cluster; the elements labeled 2 make up a second cluster;
			% and so on.
			%
			% [CLU, PEAK] = CLUSTERIZE(MAP) also returns the indices in the
			% map data of peak elements. If PEAK is requested, clusters
			% will be ordered in terms of decreasing peak height, and peaks
			% will be ordered by cluster number and decreasing height.

			arguments
				this(1,1)		ni.dataset.Map
			end

			dataArray = this.data;
			dataArray(~this.mask) = NaN;

			if nargout > 1
				[clu, peak] = clusterize(this.space, dataArray);
			else
				clu = clusterize(this.space, dataArray);
			end
		end

		function peak = peaks (this)
			%PEAKS      Find peaks in a map
			%
			% PEAK = PEAKS(MAP) finds peak values in the map MAP. A peak is
			% defined as a voxel of node holding a value greater or equal
			% than all its neighbours.
			%
			% PEAK will be a vector of indices into map data, corresponding
			% to the locations of the peaks, ordered by decreasing height.

			peak = peaks(this.space, this.data);
		end

		function [bas, peak] = watershed (this, peak)
			%WATERSHED Watershed transform
			% BAS = WATERSHED(MAP, PEAK) computes a label matrix identifying
			% the watershed regions in the map MAP, i.e., the catchment
			% basins in which the map can be clusterized. Note that the operation
			% performed is the reverse of the conventional watershed algorithm, in
			% that it  defines negative catchment basins around each local maximum.
			%
			% PEAK is an optional array of peak indices, as returned by the
			% PEAKS method. If omitted, it will be computed.
			%
			% BAS will be an array of integers the same size as MAP data.
			% The elements of BAS are integer values greater than or equal to 0.
			% The elements labeled 0 mark points with NaN data. The elements
			% labeled 1 belong to the first catchment basin, the elements labeled
			% 2 belong to the second catchment basin, and so on.
			%
			% [BAS, PEAK] = WATERSHED(MAP) also returns the indices in MAP of the
			% peak element of each catchment basin.

			arguments
				this(1,1)		ni.dataset.Map
				peak			double {mustBeInteger, mustBePositive} = []
			end

			[bas, peak] = watershed(this.space, this.data, peak);
		end

		function [varargout] = smooth (this, fwhm, arg)
			%SMOOTH Smooth map
			% DAT = SMOOTH(MAP, FWHM) smooths a map with a 3D Gaussian
			% filter with a full-width-at-half maximum of FWHM millimeters,
			% and returns the smoothed data.
			%
			% SMOOTH(MAP, FWHM) smooths the map in-place.

			arguments
				this			ni.dataset.Map
				fwhm			double {mustBeReal, mustBeFinite, mustBePositive}
				arg.precomputedDistances(1,:)	ni.space.surface.GeodesicDistances = ni.space.surface.GeodesicDistances.empty
				arg.scaleByNodeArea(1,1)		logical = true
			end

			n = numel(this);
			inPlace = nargout == 0;
			if ~inPlace
				if nargout < n
					error("Too few output arguments.");
				elseif nargout > n
					error("Too many output arguments.");
				end
				varargout = cell(1, numel(this));
			end
			arg = namedargs2cell(arg);

			for i=1:numel(this)
				checkPositions(this(i).group, this(i).structureIndex);
				dat = this(i).data;
				dat(~this(i).mask) = NaN;
				dat = smooth(this(i).space, dat(:)', fwhm, arg{:});
				dat = reshape(dat, this(i).dim);
				if inPlace
					this(i).data = dat;
				else
					varargout{i} = dat;
				end
			end
		end
		
		function C = clusterization (this, varargin)
			C = ni.dataset.cluster.Clusterization(this, varargin{:});
		end
	end

	methods (Access = private)
		function dat = reconstructMap (this, data)
			if isa(this.space, 'ni.space.volume.Subvolume')
				dat = zeros(this.space.numVoxels, class(data));
				dat(this.space.voxelList) = data;
			else
				dat = data;
			end
		end

		function conndef = connectivity (this)
			if this.isSurface
				conndef = this.space;
			elseif this.dim(3) == 1
				conndef = true(3,3);
			else
				conndef = logical(cat(3, [0 1 0; 1 1 1; 0 1 0], [1 1 1; 1 1 1; 1 1 1], [0 1 0; 1 1 1; 0 1 0]));
			end
		end

		function [groups, groupIdx, dim] = getGroups (this)
			[groups, ~, groupIdx] = unique([this.group]);
			dim = zeros(length(groups), 3);
			index = zeros(size(groups));
			for i=1:length(groups)
				try
					index(i) = unique([this(groupIdx==i).structureIndex]);
				catch
					error('Maps have different shapes.');
				end
				if groups(i).isSurface(index(i))
					dim(i,1) = groups(i).dim{index(i)}(1);
				else
					dim(i,1:3) = groups(i).dim{index(i)};
				end
			end
			if numel(groups) > 1
				assert(~any(any(diff(dim,1,1))), 'Maps have different shapes.');
				dim = dim(1,:);
			end
			dim = dim(dim > 0);
		end
	end
end

function [buf,MG,x,ff] = loadbuf(M, samp, fwhm)
	MG      = M.space.matrix;
	d       = M.space.numVoxels;
	vx      = M.space.voxelSize;
	sk      = max([1 1 1], round(samp*[1 1 1]./vx));
	[x1,x2] = ndgrid(1:sk(1):d(1), 1:sk(2):d(2));
	x3      = 1:sk(3):d(3);
	x       = {x1,x2,x3};

	% Fudge Factor
	% to (approximately) account for non-independence of voxels
	s       = (fwhm+mean(vx))/sqrt(8*log(2));              % Standard deviation
	ff      = prod(4*pi*(s./vx./sk).^2 + 1)^(1/2);

	% Old version of fudge factor
	%ff  = max(1,ff^3/prod(sk)/abs(det(V(1).mat(1:3,1:3))));

	% Load the image
	[x1,x2,x3] = ndgrid(1:sk(1):d(1), 1:sk(2):d(2), 1:sk(3):d(3));
	g = interpn(M.data, x1, x2, x3, 'linear');
	d = size(g);
	mn = min(g(:));
	mx = max(g(:));
	sf = [mn 1;mx 1]\[1;4000];
	h  = zeros(4000,1);
	for i=1:d(3)
		p = g(:,:,i);
		p = p(isfinite(p) & (p~=0) & (p~=-3024));
		p = round(p*sf(1)+sf(2));
		h = h + accumarray(p(:),1,[4000,1]);
	end
	h  = cumsum(h)/sum(h);
	mn = (find(h>(0.0005),1)-sf(2))/sf(1);
	mx = (find(h>(0.9995),1)-sf(2))/sf(1);
	sf = [mn 1;mx 1]\[0;255];

	cl = cell(1,d(3));
	buf = struct('nm',cl,'msk',cl,'g',cl);
	for i=1:d(3)
		gz         = g(:,:,i);
		buf(i).msk = isfinite(gz) & gz~=0;
		buf(i).nm  = sum(buf(i).msk(:));
		gz         = gz(buf(i).msk)*sf(1)+sf(2);
		buf(i).g   = uint8(max(min(round(gz),255),0));
	end
end

function [M,ll,h0] = affreg(buf,MG,x,ff,M,regtyp,maxit)
	% Mutual Information Registration

	tpm = spm_load_priors8(spm_vol(fullfile(spm('Dir'),'tpm','TPM.nii')));
	if nargin<8, maxit=200; end

	x1 = x{1};
	x2 = x{2};
	x3 = x{3};
	[mu,isig] = spm_affine_priors(regtyp);
	mu        = [zeros(6,1) ; mu];
	Alpha0    = [eye(6,6)*0.00001 zeros(6,6) ; zeros(6,6) isig]*ff;

	if ~isempty(M)
		sol  = M2P(M);
	else
		sol  = mu;
	end

	ll   = -Inf;
	krn  = spm_smoothkern(4,(-256:256)',0);

	spm_plot_convergence('Init','Registering','Log-likelihood','Iteration');
	h1       = ones(256,numel(tpm.dat));
	nsearch  = 12;
	for iter=1:maxit

		stepsize = 1;
		for search = 1:nsearch
			if iter>1
				sol1    = sol - stepsize*dsol;
			else
				sol1    = sol;
			end
			penalty = 0.5*(sol1-mu)'*Alpha0*(sol1-mu);
			M       = P2M(sol1);
			T       = tpm.M\M*MG;

			%fprintf('%g\t%g\t%g\t%g\t%g\t%g\t%g\t%g\t%g\t%g\t%g\t%g | %g\n', sol1,penalty);
			%global st
			%st.vols{1}.premul = P2M(sol1);
			%spm_orthviews('Redraw')
			%drawnow

			y1a     = T(1,1)*x1 + T(1,2)*x2 + T(1,4);
			y2a     = T(2,1)*x1 + T(2,2)*x2 + T(2,4);
			y3a     = T(3,1)*x1 + T(3,2)*x2 + T(3,4);

			for i=1:length(x3)
				if ~buf(i).nm, continue; end
				y1    = y1a(buf(i).msk) + T(1,3)*x3(i);
				y2    = y2a(buf(i).msk) + T(2,3)*x3(i);
				y3    = y3a(buf(i).msk) + T(3,3)*x3(i);

				msk   = y3>=1;
				y1    = y1(msk);
				y2    = y2(msk);
				y3    = y3(msk);
				b     = spm_sample_priors8(tpm,y1,y2,y3);
				buf(i).b    = b;
				buf(i).msk1 = msk;
				buf(i).nm1  = sum(buf(i).msk1);
			end

			ll1 = 0;
			for subit=1:32
				h0  = zeros(256,numel(tpm.dat))+eps;
				if ~rem(subit,4)
					ll0 = ll1;
					ll1 = 0;
				end
				for i=1:length(x3)
					if ~buf(i).nm || ~buf(i).nm1, continue; end
					gm    = double(buf(i).g(buf(i).msk1))+1;
					q     = zeros(numel(gm),size(h0,2));
					for k=1:size(h0,2)
						q(:,k) = h1(gm(:),k).*buf(i).b{k};
					end
					sq = sum(q,2) + eps;
					if ~rem(subit,4)
						ll1 = ll1 + sum(log(sq));
					end
					for k=1:size(h0,2)
						h0(:,k) = h0(:,k) + accumarray(gm,q(:,k)./sq,[256 1]);
					end
				end
				h1  = conv2((h0+eps)/sum(h0(:)+eps),krn,'same');
				h1  = h1./(sum(h1,2)*sum(h1,1));
				if ~rem(subit,4)
					if (ll1-ll0)/sum(h0(:)) < 1e-5, break; end
				end
			end
			for i=1:length(x3)
				buf(i).b    = [];
				buf(i).msk1 = [];
			end

			ssh   = sum(h0(:));
			ll1   = (sum(sum(h0.*log(h1))) - penalty)/ssh/log(2);
			%fprintf('%g\t%g\n', sum(sum(h0.*log2(h1)))/ssh, -penalty/ssh);
			%spm_plot_convergence('Set',ll1);

			if iter==1, break; end               % No need for search
			if abs(ll1-ll)<1e-4, return; end     % Seems to have converged
			if (ll1<ll)
				stepsize = stepsize*0.5;        % Worse solution. Try again
				if search==nsearch, return; end % Give up trying
			else
				break;                           % Better solution.  Carry on to next GN step.
			end
		end
		oh1   = h1; %#ok<NASGU> 
		ll    = ll1;
		sol   = sol1;
		spm_plot_convergence('Set',ll);

		% Compute 1st and approximate second derivatives for computing Gauss-Newton update
		Alpha = zeros(12);   % 2nd derivatives with respect to an affine transform
		Beta  = zeros(12,1); % 1st derivatives with respect to an affine transform
		for i=1:length(x3)   % Loop over slices
			if ~buf(i).nm, continue; end
			gi    = double(buf(i).g)+1;
			y1    = y1a(buf(i).msk) + T(1,3)*x3(i);
			y2    = y2a(buf(i).msk) + T(2,3)*x3(i);
			y3    = y3a(buf(i).msk) + T(3,3)*x3(i);

			msk   = y3>=1;
			y1    = y1(msk);
			y2    = y2(msk);
			y3    = y3(msk);
			gi    = gi(msk);

			nz    = size(y1,1);
			if nz
				mi    = zeros(nz,1) + eps;
				dmi1  = zeros(nz,1);
				dmi2  = zeros(nz,1);
				dmi3  = zeros(nz,1);
				[b, db1, db2, db3] = spm_sample_priors8(tpm,y1,y2,y3);

				for k=1:size(h0,2)
					tmp  = h1(gi,k);
					mi   = mi   + tmp.*b{k};
					dmi1 = dmi1 + tmp.*db1{k};
					dmi2 = dmi2 + tmp.*db2{k};
					dmi3 = dmi3 + tmp.*db3{k};
				end
				dmi1 = dmi1./mi;
				dmi2 = dmi2./mi;
				dmi3 = dmi3./mi;

				% Convert from derivatives w.r.t. displacements at each voxel to
				% derivatives w.r.t. affine basis functions (at each voxel).
				x1m  = x1(buf(i).msk); x1m = x1m(msk);
				x2m  = x2(buf(i).msk); x2m = x2m(msk);
				x3m  = x3(i);
				A = [dmi1.*x1m dmi2.*x1m dmi3.*x1m...
					dmi1.*x2m dmi2.*x2m dmi3.*x2m...
					dmi1 *x3m dmi2 *x3m dmi3 *x3m...
					dmi1      dmi2      dmi3];
				Alpha = Alpha + A'*A;      % Update Hessian
				Beta  = Beta  - sum(A,1)'; % Update gradient
			end
		end
		drawnow;

		% Convert from derivatives w.r.t. affine matrix, to derivatives w.r.t. parameters
		R     = derivs(tpm.M,sol,MG);
		Alpha = R'*Alpha*R;
		Beta  = R'*Beta;

		% Gauss-Newton increment direction
		dsol  = ((Alpha+Alpha0)\(Beta+Alpha0*(sol-mu)));
	end

	spm_plot_convergence('Clear');
	M = P2M(sol);
end

function P = M2P(M)
	% Polar decomposition parameterisation of affine transform,
	% based on matrix logs
	J  = M(1:3,1:3);
	V  = sqrtm(J*J');
	R  = V\J;

	lV = logm(V);
	lR = -logm(R);
	if sum(sum(imag(lR).^2))>1e-6
		error('Rotations by pi are still a problem.');
	end
	P       = zeros(12,1);
	P(1:3)  = M(1:3,4);
	P(4:6)  = lR([2 3 6]);
	P(7:12) = lV([1 2 3 5 6 9]);
	P       = real(P);
end

function M = P2M(P)
	% Polar decomposition parameterisation of affine transform,
	% based on matrix logs

	% Translations
	D      = P(1:3);
	D      = D(:);

	% Rotation part
	ind    = [2 3 6];
	T      = zeros(3);
	T(ind) = -P(4:6);
	R      = expm(T-T');

	% Symmetric part (zooms and shears)
	ind    = [1 2 3 5 6 9];
	T      = zeros(3);
	T(ind) = P(7:12);
	V      = expm(T+T'-diag(diag(T)));

	M      = [V*R D ; 0 0 0 1];
end

function R = derivs(MF,P,MG)
	% Numerically compute derivatives of Affine transformation matrix w.r.t.
	% changes in the parameters.
	R  = zeros(12,12);
	M0 = MF\P2M(P)*MG;
	M0 = M0(1:3,:);
	for i=1:12
		dp     = 0.0000001;
		P1     = P;
		P1(i)  = P1(i) + dp;
		M1     = MF\P2M(P1)*MG;
		M1     = M1(1:3,:);
		R(:,i) = (M1(:)-M0(:))/dp;
	end
end
