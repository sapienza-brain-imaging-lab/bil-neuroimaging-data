classdef NiftiHeader
	properties (GetAccess = public, SetAccess = public, AbortSet)
		format(1,1)				string {mustBeMember(format,["NIFTI-1","NIFTI-2"])} = "NIFTI-1"
	end

	properties (GetAccess = public, SetAccess = public, Dependent, AbortSet)
		dataType(1,1)			datatype
		numVoxels(1,:)			double {mustBeInteger, mustBePositive, mustBeFinite}
		voxelSize(1,:)			double {mustBeReal, mustBePositive, mustBeFinite}
		slope(1,1)				double {mustBeReal, mustBeFinite}
		intercept(1,1)			double {mustBeReal, mustBeFinite}
		calibrationMax(1,1)		double {mustBeReal, mustBeFinite}
		calibrationMin(1,1)		double {mustBeReal, mustBeFinite}
		sliceTiming(1,1)		ni.image.nifti.SliceTiming
		timeOffset(1,1)			double {mustBeReal, mustBeNonnegative, mustBeFinite}
		spatialUnits(1,1)		ni.image.nifti.SpatialUnits
		temporalUnits(1,1)		ni.image.nifti.TemporalUnits
		description(1,1)		string
		auxiliaryFile(1,1)		string
		qform(1,1)				ni.space.volume.Volume
		sform(1,1)				ni.space.volume.Volume
		intent(1,1)				ni.image.Intent
		matFile(4,4,:)			double {mustBeReal, mustBeFinite}
	end

	properties (GetAccess = public, SetAccess = public, AbortSet)
		extension(1,:)			ni.image.nifti.extensions.NiftiExtension
	end

	properties (GetAccess = {?ni.image.nifti.NiftiFile}, SetAccess = private)
		endianness = io.constants.Endianness.Default
		sizeof_hdr = 348
		vox_offset = 352
	end

	properties (Access = private)
		datatype       = 4
		bitpix         = 16
		dim            = [3 64 64 30 1 1 1 1]
		pixdim         = [1  3  3  3 1 1 1 1]
		scl_slope      = 1
		scl_inter      = 0
		cal_max        = 0
		cal_min        = 0
		slice_duration = 0
		toffset        = 0
		slice_start    = 0
		slice_end      = 0
		descrip        = char(zeros(1,80))
		aux_file       = char(zeros(1,24))
		qform_code     = 0
		sform_code     = 2
		quatern_bcd    = [1 1 1]
		qoffset_xyz    = [0 0 0]
		srow_xyz       = [-3 0 0; 0 3 0; 0 0 3; 94.5 -94.5 -43.5]
		slice_code     = 0
		xyzt_units     = 0
		intent_code    = 0
		intent_name    = char(zeros(1,16))
		intent_p       = [0 0 0]
		dim_info       = 0
		mat_file       = []
	end

	properties (Access = private, Constant)
		dataTypes = [1 256 2 4 512 8 768 1024 1280 16 64 1536 32 1792 2048 128 2304]
		dataNames = ["Binary", "Int8", "Uint8", "Int16", "Uint16", "Int32", ...
			"Uint32", "Int64", "Uint64", "Single", "Double", "Float128", "Complex64", ...
			"Complex128", "Complex256", "RGB", "RGBA"]
	end

	methods (Access = ?ni.image.nifti.NiftiFile, Static)
		function this = load (file, reader)
			this = ni.image.nifti.NiftiHeader;
			this = readHeader(this, file, reader);
			this = readExtensions(this, file, reader);
		end
	end

	methods (Access = ?ni.image.nifti.NiftiFile)
		function this = save (this, writer)
			this = saveHeader(this, writer);
		end
	end

	methods
		function dataType = get.dataType (this)
			dataType = this.dataNames(this.datatype == this.dataTypes);
			if isempty(dataType)
				dataType = "Unknown";
			end
			try
				dataType = datatype(dataType);
			catch
				error('Unsupported NIFTI dataType: %d (%s).', this.datatype, dataType);
			end
		end

		function this = set.dataType (this, dataType)
			this.datatype = this.dataTypes(string(dataType) == this.dataNames);
			this.bitpix = dataType.bitsPerElement;
		end

		function dim = get.numVoxels (this)
			dim = double(this.dim(1 + (1:this.dim(1))));
		end

		function this = set.numVoxels (this, dim)
			if length(dim) < 1 || length(dim) > 7
				error('nifti:dimension', 'NIFTI data must have 1 to 7 dimensions.');
			end
			ndim = max(3, find([2, dim] > 1, 1, 'last')-1);
			this.dim = [ndim, dim, ones(1,7-length(dim))];
		end

		function pixdim = get.voxelSize (this)
			ndims  = this.dim(1);
			pixdim = this.pixdim(1 + (1:ndims));
			if ndims > 3
				pixdim(4) = this.pixdim(4) * this.temporalUnits.multiplier;
			end
			ndims = min(ndims,3);
			pixdim(1:ndims) = pixdim(1:ndims) * this.spatialUnits.multiplier;
		end

		function this = set.voxelSize (this, pixdim)
			ndims = this.dim(1);
			if length(pixdim) ~= ndims
				error('nifti:dimension', 'This NIFTI dataset has %d dimensions.', this.dim(1));
			end
			if ndims > 3
				pixdim(4) = pixdim(4) / this.temporalUnits.multiplier;
			end
			sdims = min(ndims,3);
			pixdim(1:sdims) = pixdim(1:sdims) / this.spatialUnits.multiplier;
			this.pixdim(1 + (1:ndims)) = pixdim;
		end

		function slope = get.slope (this)
			slope = this.scl_slope;
		end

		function this = set.slope (this, slope)
			this.scl_slope = slope;
		end

		function intercept = get.intercept (this)
			intercept = this.scl_inter;
		end

		function this = set.intercept (this, intercept)
			this.scl_inter = intercept;
		end

		function calibrationMax = get.calibrationMax (this)
			calibrationMax = this.cal_max;
		end

		function this = set.calibrationMax (this, calibrationMax)
			this.cal_max = calibrationMax;
		end

		function calibrationMin = get.calibrationMin (this)
			calibrationMin = this.scl_slope;
		end

		function this = set.calibrationMin (this, calibrationMin)
			this.cal_min = calibrationMin;
		end

		function sliceTiming = get.sliceTiming (this)
			sliceTiming = ni.image.nifti.SliceTiming;
			if this.dim(1) > 3
				try
					sliceTiming.repetitionTime = this.pixdim(5) * this.temporalUnits.multiplier;
				catch
					warning('nifti:headertr', 'Problem in NIFTI header: Invalid repetition time %d', this.pixdim(5) * this.temporalUnits.multiplier);
				end
			end
			try
				sliceTiming.sliceOrder = this.slice_code;
			catch
				warning('nifti:headerslc', 'Problem in NIFTI header: Invalid SLICE_CODE %d', this.slice_code);
			end
			try
				sliceTiming.sliceDuration = this.slice_duration * this.temporalUnits.multiplier;
			catch
				if this.pixdim(5) > 1
					warning('nifti:headersld', 'Problem in NIFTI header: Invalid slice duration %d', this.slice_duration * this.temporalUnits.multiplier);
				end
			end
			if this.slice_start >= 0 && this.slice_end > this.slice_start
				sliceTiming.firstSlice = this.slice_start + 1;
				sliceTiming.lastSlice  = this.slice_end + 1;
			else
				sliceTiming.firstSlice = 1;
				sliceTiming.lastSlice  = this.dim(4);
			end
			frequencyDimension = bitand(this.dim_info, 3);
			phaseDimension     = bitand(bitshift(this.dim_info, -2), 3);
			sliceDimension     = bitand(bitshift(this.dim_info, -4), 3);
			if frequencyDimension
				sliceTiming.dimensionType(frequencyDimension) = ni.image.nifti.VolumeDirection.Frequency;
			end
			if phaseDimension
				sliceTiming.dimensionType(phaseDimension) = ni.image.nifti.VolumeDirection.Phase;
			end
			if sliceDimension
				sliceTiming.dimensionType(sliceDimension) = ni.image.nifti.VolumeDirection.Slice;
			end
		end

		function this = set.sliceTiming (this, sliceTiming)
			this.pixdim(5)		= sliceTiming.repetitionTime / this.temporalUnits.multiplier;
			this.slice_duration	= sliceTiming.sliceDuration / this.temporalUnits.multiplier;
			this.slice_code		= double(sliceTiming.sliceOrder);
			this.slice_start	= sliceTiming.firstSlice - 1;
			this.slice_end		= sliceTiming.lastSlice - 1;

			this.dim_info = 0;
			for i=1:3
				switch sliceTiming.dimensionType(i)
					case ni.image.nifti.VolumeDirection.Frequency
						this.dim_info = bitor(bitand(this.dim_info, 252), uint8(i));
					case ni.image.nifti.VolumeDirection.Phase
						this.dim_info = bitor(bitand(this.dim_info, 243), bitshift(uint8(i), 2));
					case ni.image.nifti.VolumeDirection.Slice
						this.dim_info = bitor(bitand(this.dim_info, 207), bitshift(uint8(i), 4));
				end
			end
		end

		function timeOffset = get.timeOffset (this)
			timeOffset = this.toffset * this.temporalUnits.multiplier;
		end

		function this = set.timeOffset (this, timeOffset)
			this.toffset = timeOffset / this.temporalUnits.multiplier;
		end

		function spatialUnits = get.spatialUnits (this)
			spatialUnits = ni.image.nifti.SpatialUnits.get(bitand(this.xyzt_units, 7));
		end

		function this = set.spatialUnits (this, spatialUnits)
			this.xyzt_units = bitor(bitand(this.xyzt_units, 248), spatialUnits.code);
		end

		function temporalUnits = get.temporalUnits (this)
			temporalUnits = ni.image.nifti.TemporalUnits.get(bitand(this.xyzt_units, 56));
		end

		function this = set.temporalUnits (this, temporalUnits)
			this.xyzt_units = bitor(bitand(this.xyzt_units, 199), temporalUnits.code);
		end

		function description = get.description (this)
			j = find(this.descrip == 0, 1);
			if isempty(j)
				description = string(this.descrip);
			else
				description = string(this.descrip(1:j-1));
			end
		end

		function this = set.description (this, description)
			description = char(description);
			n = min(length(description), 80);
			this.descrip(1:n) = description(1:n);
		end

		function auxiliaryFile = get.auxiliaryFile (this)
			j = find(this.aux_file == 0, 1);
			if isempty(j)
				auxiliaryFile = this.aux_file;
			else
				auxiliaryFile = this.aux_file(1:j-1);
			end
			auxiliaryFile = string(auxiliaryFile);
		end

		function this = set.auxiliaryFile (this, auxiliaryFile)
			auxiliaryFile = char(auxiliaryFile);
			n = min(length(auxiliaryFile), 24);
			this.aux_file(1:n) = auxiliaryFile(1:n);
		end

		function qform = get.qform (this)
			qform = ni.space.volume.Volume(this.numVoxels(1:3));
			try
				qform.dataSpace = ni.types.DataSpace(this.qform_code);
			catch
				warning('nifti:headerqf', 'Problem in NIFTI header: Invalid QFORM_CODE %d', this.qform_code);
			end
			ndim = this.dim(1);
			ddim = [double(this.dim(1 + (1:ndim))), 1, 1, 1];
			pdim = [double(this.voxelSize), 1, 1, 1];
			if qform.dataSpace == ni.types.DataSpace.Unknown
				vox    = pdim(1:3);
				origin = (ddim(1:3)+1)/2;
				off    = -vox.*origin;
				mat    = [vox(1) 0 0 off(1) ; 0 vox(2) 0 off(2) ; 0 0 vox(3) off(3) ; 0 0 0 1];
				mat    = diag([-1 1 1 1])*mat;
			else
				qfac = this.pixdim(1);
				if ~any(qfac == [1, -1])
					warning('nifti:headerqfac', 'Problem in NIFTI header: Invalid QFAC (PIXDIM[0]) %d', qfac);
					qfac = 1;
				end

				R = Q2M(double(this.quatern_bcd));			% Rotations from quaternions
				T = [eye(4,3) [double(this.qoffset_xyz * this.spatialUnits.multiplier), 1]'];	% Translations

				% Zooms.  Note that flips are derived from the first
				% element of pixdim, which is normally unused.
				Z = pdim(1:3);
				Z(Z<0) = 1;
				if qfac<0, Z(3) = -Z(3); end
				Z = diag(Z);
				Z = [Z, [0; 0; 0]; [0, 0, 0, 1]];
				mat = T*R*Z;

				% Convert from first voxel at [0,0,0] to first voxel at [1,1,1]
				mat = mat * [eye(4,3) [-1 -1 -1 1]'];
			end
			qform.matrix = mat;
		end

		function this = set.qform (this, qform)
			this.qform_code = min(4, double(qform.dataSpace));
			if qform.dataSpace == ni.types.DataSpace.Unknown
				this.pixdim(1:4) = [-1 qform.voxelSize];
			else
				mat = qform.matrix;

				% Convert from first voxel at [1,1,1] to first voxel at [0,0,0]
				mat = mat * [eye(4,3) [1 1 1 1]'];

				% Translations
				this.qoffset_xyz = (mat(1:3,4)./ this.spatialUnits.multiplier)';

				% Rotations and zooms
				R         = mat(1:3,1:3);
				vx        = sqrt(sum(mat(1:3,1:3).^2));
				vx(vx==0) = 1;
				R         = R * diag(1./vx);

				% Ensure that R is O(3)
				[U,S,V] = svd(R);
				R       = U*V';
				if any(abs(diag(S)-1)>1e-3)
					warning('nifti:headerqform0', 'QFORM0 representation has been rounded.');
				end

				% Ensure that R is SO(3)
				vx = vx ./ this.spatialUnits.multiplier;
				if det(R)>0
					this.pixdim(1:4) = [ 1 vx];
				else
					R                = R*diag([1 1 -1]);
					this.pixdim(1:4) = [-1 vx];
				end

				% Convert to quaternions
				this.quatern_bcd = M2Q(R);
			end
		end

		function sform = get.sform (this)
			sform = ni.space.volume.Volume(this.numVoxels(1:3));
			try
				sform.dataSpace = ni.types.DataSpace(this.sform_code);
			catch
				warning('nifti:headersform', 'Problem in NIFTI header: Invalid SFORM_CODE %d', this.sform_code);
			end
			if sform.dataSpace == ni.types.DataSpace.Unknown
				sform(1) = [];
			else
				mat = double(this.srow_xyz') .* this.spatialUnits.multiplier;
				mat = [mat; 0 0 0 1];

				% Convert from first voxel at [0,0,0] to first voxel at [1,1,1]
				mat = mat * [eye(4,3) [-1 -1 -1 1]'];
				sform.matrix = mat;
			end
		end

		function this = set.sform (this, sform)
			this.sform_code = double(sform.dataSpace);
			if sform.dataSpace ~= ni.types.DataSpace.Unknown
				mat = sform.matrix;
				mat = mat * [eye(4,3) [1 1 1 1]'];
				this.srow_xyz = mat(1:3,:)' ./ this.spatialUnits.multiplier;
			end
		end

		function intent = get.intent (this)
			intent = ni.image.Intent(this.intent_code);
			intent = setParameters(intent, this.intent_p);
			j = find(this.intent_name == 0, 1);
			if isempty(j)
				intent.intent = this.intent_name;
			else
				intent.intent = this.intent_name(1:j-1);
			end
		end

		function this = set.intent (this, intent)
			this.intent_code = int16(double(intent.code));
			this.intent_p = getParameters(intent);
			if isnumeric(this.intent_p)
				this.intent_p = [double(this.intent_p(:)'), 0, 0, 0];
				this.intent_p = this.intent_p(1:3);
			else
				this.intent_p = [0 0 0];
			end

			intentName = char(intent.intent);
			n = min(length(intentName), 16);
			this.intent_name(1:n) = intentName(1:n);
		end

		function matfile = get.matFile (this)
			matfile = this.mat_file;
		end

		function this = set.matFile (this, matFile)
			if isempty(matFile) || this.dim(5) < 2
				this.mat_file = [];
			elseif size(matFile,3) ~= this.dim(5)
				error('Wrong number of volumes in MAT file.');
			else
				this.mat_file = matFile;
			end
		end
	end

	methods (Access = private)
		function this = readHeader (this, file, reader)
			% Open file and read first four bytes (header length)
			% to determine format (NIFTI-1 or Analyze, NIFTI-2)
			% and endianness
			[p,f,e] = fileparts(file);
			this.sizeof_hdr = read(reader, 'int32', 1);
			if this.sizeof_hdr == 348
				this.format = "NIFTI-1";
				reader.swapBytes = false;
			elseif this.sizeof_hdr == 540
				this.format = "NIFTI-2";
				reader.swapBytes = false;
			elseif this.sizeof_hdr == 1543569408 % swapbytes(348)
				this.format = "NIFTI-1";
				reader.swapBytes = true;
				this.sizeof_hdr = 348;
			elseif this.sizeof_hdr == 469893120 % swapbytes(540)
				this.format = "NIFTI-2";
				reader.swapBytes = true;
				this.sizeof_hdr = 540;
			else
				error('nifti:header', 'Invalid NIFTI header.');
			end
			this.endianness = reader.endianness;

			% Read header and parse magic string, switch to Analyze format
			% if the magic string is not present in NIFTI-1 header
			switch this.format
				case "NIFTI-2"
					switch read(reader, 'char', 4)
						case ['ni2', char(0)]
							if e ~= ".hdr"
								error('nifti:header', 'Invalid magic string in NIFTI-2 header');
							end
						case ['n+2', char(0)]
							if e == ".hdr"
								error('nifti:header', 'Invalid magic string in NIFTI-2 header');
							end
						otherwise
							error('nifti:header', 'Invalid magic string in NIFTI-2 header');
					end
					if ~isequal(read(reader, 'uint8', 4), [13 10 26 10])
						error('nifti:header', 'Invalid magic string in NIFTI-2 header.');
					end
			end

			% Read SPM-generated mat file
			matfile = fullfile(p, f + ".mat");
			try
				matfile = load(matfile);
			catch
				matfile = struct;
			end

			% Parse header depending on format
			switch this.format
				case "NIFTI-1"
					reader.cursor = 39;
					this.dim_info = read(reader, 'uint8', 1);
					this.dim = read(reader, 'int16', 8);
					tmp.intent_p = read(reader, 'single', 3);
					tmp.intent_code = read(reader, 'int16', 1);
					this.datatype = read(reader, 'int16', 1);
					this.bitpix = read(reader, 'int16', 1);
					tmp.slice_start = read(reader, 'int16', 1);
					this.pixdim = read(reader, 'single', 8);
					this.vox_offset = read(reader, 'single', 1);
					this.scl_slope = read(reader, 'single', 1);
					this.scl_inter = read(reader, 'single', 1);
					tmp.slice_end = read(reader, 'int16', 1);
					tmp.slice_code = read(reader, 'uint8', 1);
					tmp.xyzt_units = read(reader, 'uint8', 1);
					this.cal_max = read(reader, 'single', 1);
					this.cal_min = read(reader, 'single', 1);
					tmp.slice_duration = read(reader, 'single', 1);
					tmp.toffset = read(reader, 'single', 1);
					skip(reader, 8);
					this.descrip = read(reader, 'char', 80);
					this.aux_file = read(reader, 'char', 24);
					tmp.qform_code = read(reader, 'int16', 1);
					tmp.sform_code = read(reader, 'int16', 1);
					tmp.quatern_bcd = read(reader, 'single', 3);
					tmp.qoffset_xyz = read(reader, 'single', 3);
					tmp.srow_xyz = read(reader, 'single', [4 3]);
					tmp.intent_name = read(reader, 'char', 16);
					magic = read(reader, 'char', 4);
					switch magic
						case ['ni1', char(0)]
							if e ~= ".hdr"
								error('nifti:header', 'Invalid magic string in NIFTI-1 header');
							end
						case ['n+1', char(0)]
							if e == ".hdr"
								error('nifti:header', 'Invalid magic string in NIFTI-1 header');
							end
						otherwise
							if e ~= ".hdr"
								error('nifti:header', 'Invalid magic string in NIFTI-1 header');
							end
							this.format = "Analyze";
					end
					if this.format == "Analyze"
						origin = [typecast([tmp.qform_code, tmp.sform_code], 'uint8'), ...
							typecast(tmp.quatern_bcd, 'uint8')];
						origin = typecast(origin(2:7), 'int16');
						this = analyze2nifti(this, origin, matfile);
						matfile = struct;
					else
						this.intent_p		= tmp.intent_p;
						this.intent_code	= tmp.intent_code;
						this.slice_start	= tmp.slice_start;
						this.slice_end		= tmp.slice_end;
						this.slice_code		= tmp.slice_code;
						this.xyzt_units		= tmp.xyzt_units;
						this.slice_duration = tmp.slice_duration;
						this.toffset		= tmp.toffset;
						this.qform_code		= tmp.qform_code;
						this.sform_code		= tmp.sform_code;
						this.quatern_bcd	= tmp.quatern_bcd;
						this.qoffset_xyz	= tmp.qoffset_xyz;
						this.srow_xyz		= tmp.srow_xyz;
						this.intent_name	= tmp.intent_name;
					end
				case "NIFTI-2"
					this.datatype = read(reader, 'int16', 1);
					this.bitpix = read(reader, 'int16', 1);
					this.dim = read(reader, 'int64', 8);
					this.intent_p = read(reader, 'double', 3);
					this.pixdim = read(reader, 'double', 8);
					this.vox_offset = read(reader, 'int64', 1);
					this.scl_slope = read(reader, 'double', 1);
					this.scl_inter = read(reader, 'double', 1);
					this.cal_max = read(reader, 'double', 1);
					this.cal_min = read(reader, 'double', 1);
					this.slice_duration = read(reader, 'double', 1);
					this.toffset = read(reader, 'double', 1);
					this.slice_start = read(reader, 'int64', 1);
					this.slice_end = read(reader, 'int64', 1);
					this.descrip = read(reader, 'char', 80);
					this.aux_file = read(reader, 'char', 24);
					this.qform_code = read(reader, 'int32', 1);
					this.sform_code = read(reader, 'int32', 1);
					this.quatern_bcd = read(reader, 'double', 3);
					this.qoffset_xyz = read(reader, 'double', 3);
					this.srow_xyz = read(reader, 'double', [4 3]);
					this.slice_code = read(reader, 'int32', 1);
					this.xyzt_units = read(reader, 'int32', 1);
					this.intent_code = read(reader, 'int32', 1);
					this.intent_name = read(reader, 'char', 16);
					this.dim_info = read(reader, 'uint8', 1);
			end

			% Adjust slope
			if this.scl_slope == 0 && this.scl_inter == 0
				this.scl_slope = 1;
			end

			% Process MAT file
			if isfield(matfile, 'mat') && size(matfile.mat,3) > 1
				this.mat_file = matfile.mat;
			end

			% Validate header fields
			this = validateHeader(this, file);
		end

		function this = readExtensions (this, file, reader)
			this.extension(:) = [];

			% Read past the header to find NIFTI extensions
			[~,~,e] = fileparts(file);
			if e == ".hdr"
				readLimit = file.numBytes;
			else
				readLimit = this.vox_offset;
			end
			try
				reader.cursor = this.sizeof_hdr;
				extHeader = read(reader, 'uint8', 4);
			catch
				return;	% No additional four bytes -> no extensions
			end
			if extHeader(1) == 0
				return;
			end

			pos = this.sizeof_hdr + 4;
			while pos < readLimit
				try
					reader.cursor = pos;
					eheader = double(read(reader, 'int32', 2));
				catch
					return;
				end
				pos = pos + eheader(1);
				if eheader(1) == 0 || mod(eheader(1), 16) || pos > readLimit
					return;
				end
				this.extension(end+1) = ni.image.nifti.extensions.NiftiExtension.load(reader, eheader(1)-8, eheader(2));
			end
		end

		function this = analyze2nifti (this, origin, matfile)
			switch this.datatype	% For SPM2 compatibility
				case 130, this.datatype = 256; %  int8
				case 132, this.datatype = 512; % uint16
				case 136, this.datatype = 768; % uint32
			end

			% Default orientation
			V = ni.space.volume.Volume(this.dim(2:4));
			V.dataSpace = ni.types.DataSpace.Native;
			if any(origin)
				origin = double(origin);
			else
				origin = (double(this.dim(2:4))+1)/2;
			end
			vox = double(this.pixdim(2:4));
			flp = vox(1) >= 0;
			vox(vox == 0) = 1;
			off    = -vox.*origin;
			mat    = [vox(1) 0 0 off(1) ; 0 vox(2) 0 off(2) ; 0 0 vox(3) off(3) ; 0 0 0 1];
			if flp %Assuming that image is stored left-handed
				mat = diag([-1 1 1 1])*mat;
			end
			V.matrix = mat;
			this.qform = V;

			% Apply MAT file if existing
			if isfield(matfile,'M') && ~isfield(matfile,'mat')	% For SPM99 compatibility
				matfile.mat = diag([-1 1 1 1])*matfile.M;
			end
			if isfield(matfile,'mat')
				V.dataSpace = ni.types.DataSpace.Aligned;
				V.matrix = matfile.mat;
			end
			this.sform = V;
		end

		function this = validateHeader (this, file)
			W = warning;
			warning('off', 'backtrace');
			errstr = '';

			dt = this.dataNames(this.datatype == this.dataTypes);
			if isempty(dt)
				dt = "Unknown";
			end
			try
				dt = datatype(dt);
				if this.bitpix ~= dt.bitsPerElement
					warning('nifti:headerbitpix', 'Number of bits per pixel (BITPIX) should be %d, not %d.', dt.bitsPerElement, this.bitpix);
					this.bitpix = dt.bitsPerElement;
				end
			catch
				this.datatype = 2;
				errstr = sprintf('%s\nUnsupported NIFTI dataType: %d (%s).', errstr, this.datatype, dt);
			end

			if this.dim(1) < 1 || this.dim(1) > 7 || any(this.dim(1 + (1:this.dim(1))) < 1)
				this.dim = [3 64 64 30 1 1 1 1];
				errstr = sprintf('%s\nInvalid NIFTI dimensions (DIM).', errstr);
			end

			if this.pixdim(1) ~= -1
				if this.pixdim(1) ~= 1
					warning('nifti:headerpixdim', 'Orientation field (PIXDIM[0]) should be either 1 or -1, but is %d: assuming 1.', this.pixdim(1));
				end
				this.pixdim(1) = 1;
			end

			j = find(this.pixdim(1 + (1:this.dim(1))) <= 0);
			for i=find(j <= 3)
				if this.dim(i+1) == 1
					warning('nifti:headerpixdim', 'Pixel dimension (PIXDIM) for dimension %d should not be %d: assuming 1.', j(i), this.pixdim(j(i)+1));
				else
					errstr = sprintf('%s\nPixel dimension (PIXDIM) for dimension %d cannot be %d.', errstr, j(i), this.pixdim(j(i)+1));
				end
			end
			for i=find(j > 3)
				warning('nifti:headerpixdim', 'Pixel dimension (PIXDIM) for dimension %d should not be %d: assuming 1.', j(i), this.pixdim(j(i)+1));
			end
			this.pixdim(j+1) = 1;

			[~,~,e] = fileparts(file);
			if e == ".hdr"
				minoffset = 0;
			else
				switch this.format
					case "NIFTI-1"
						minoffset = 352;
					case 'NIFTI-2'
						minoffset = 544;
				end
			end
			if this.vox_offset < minoffset
				this.vox_offset = minoffset;
				errstr = sprintf('%s\nInvalid start of data (VOX_OFFSET).', errstr);
			end

			warning(W);
			if ~isempty(errstr)
				error('nifti:invalidheader', errstr);
			end
		end

		function this = saveHeader (this, writer)
			extensionBuffer = saveExtensions(this);
			if this.format == "Analyze"
				this.format = "NIFTI-1";
			end
			switch this.format
				case "NIFTI-1"
					this.sizeof_hdr = 348;
					magicStr = ['n+1', char(0)];
				case "NIFTI-2"
					this.sizeof_hdr = 540;
					magicStr = ['n+2', char([0 13 10 26 10])];
			end
			if endsWith(writer.name, ".hdr")
				this.vox_offset = 0;
				magicStr(2) = 'i';
			else
				this.vox_offset = this.sizeof_hdr + 4 + length(extensionBuffer);
				this.vox_offset = ceil(this.vox_offset / 16) * 16;
			end

			switch this.format
				case "NIFTI-1"
					write(writer, int32(this.sizeof_hdr));
					write(writer, zeros(1, 35, 'uint8'));
					write(writer, uint8(this.dim_info));
					write(writer, int16(this.dim));
					write(writer, single(this.intent_p));
					write(writer, int16(this.intent_code));
					write(writer, int16(this.datatype));
					write(writer, int16(this.bitpix));
					write(writer, int16(this.slice_start));
					write(writer, single(this.pixdim));
					write(writer, single(this.vox_offset));
					write(writer, single(this.scl_slope));
					write(writer, single(this.scl_inter));
					write(writer, int16(this.slice_end));
					write(writer, uint8(this.slice_code));
					write(writer, uint8(this.xyzt_units));
					write(writer, single(this.cal_max));
					write(writer, single(this.cal_min));
					write(writer, single(this.slice_duration));
					write(writer, single(this.toffset));
					write(writer, int32([0 0]));
					write(writer, this.descrip);
					write(writer, this.aux_file);
					write(writer, int16(this.qform_code));
					write(writer, int16(this.sform_code));
					write(writer, single(this.quatern_bcd));
					write(writer, single(this.qoffset_xyz));
					write(writer, single(this.srow_xyz(:)));
					write(writer, this.intent_name);
					write(writer, magicStr);
				case "NIFTI-2"
					write(writer, int32(this.sizeof_hdr));
					write(writer, magicStr);
					write(writer, int16(this.datatype));
					write(writer, int16(this.bitpix));
					write(writer, int64(this.dim));
					write(writer, double(this.intent_p));
					write(writer, double(this.pixdim));
					write(writer, int64(this.vox_offset));
					write(writer, double(this.scl_slope));
					write(writer, double(this.scl_inter));
					write(writer, double(this.cal_max));
					write(writer, double(this.cal_min));
					write(writer, double(this.slice_duration));
					write(writer, double(this.toffset));
					write(writer, int64(this.slice_start));
					write(writer, int64(this.slice_end));
					write(writer, this.descrip);
					write(writer, this.aux_file);
					write(writer, int32(this.qform_code));
					write(writer, int32(this.sform_code));
					write(writer, double(this.quatern_bcd));
					write(writer, double(this.qoffset_xyz));
					write(writer, double(this.srow_xyz(:)));
					write(writer, int32(this.slice_code));
					write(writer, int32(this.xyzt_units));
					write(writer, int32(this.intent_code));
					write(writer, this.intent_name);
					write(writer, uint8(this.dim_info));
					write(writer, zeros(1,15,'uint8'));
			end

			if isempty(this.extension)
				write(writer, uint8([0 0 0 0]));
			else
				write(writer, uint8([1 0 0 0]));
				write(writer, extensionBuffer);
			end
		end

		function buffer = saveExtensions (this)
			buffer = cell(size(this.extension));
			for i=1:numel(this.extension)
				[ecode, data]	= save(this.extension(i));
				if isstring(data)
					data		= uint8(char(data));
				elseif ischar(data)
					data		= uint8(data);
				else
					data		= typecast(data, 'uint8');
				end
				siz				= ceil((length(data) + 8) / 16) * 16;
				header			= typecast(uint32([siz, ecode]), 'uint8');
				buffer{i}		= [header, data, zeros(1, siz-8-length(data), 'uint8')];
			end
			buffer = cat(2, buffer{:});
		end
	end
end


function M = Q2M(Q)
	% Generate a rotation matrix from a quaternion xi+yj+zk+w,
	% where Q = [x y z], and w = 1-x^2-y^2-z^2.
	% See: http://skal.planet-d.net/demo/matrixfaq.htm
	% _______________________________________________________________________
	% Copyright (C) 2008 Wellcome Trust Centre for Neuroimaging

	%
	% $Id: Q2M.m 1143 2008-02-07 19:33:33Z spm $


	w = sqrt(1 - sum(Q.^2));
	x = Q(1); y = Q(2); z = Q(3);
	if w<1e-7
		w = 1/sqrt(x*x+y*y+z*z);
		x = x*w;
		y = y*w;
		z = z*w;
		w = 0;
	end
	xx = x*x; yy = y*y; zz = z*z; ww = w*w;
	xy = x*y; xz = x*z; xw = x*w;
	yz = y*z; yw = y*w; zw = z*w;
	M = [...
		(xx-yy-zz+ww)      2*(xy-zw)      2*(xz+yw) 0
		2*(xy+zw) (-xx+yy-zz+ww)      2*(yz-xw) 0
		2*(xz-yw)      2*(yz+xw) (-xx-yy+zz+ww) 0
		0              0              0  1];
end

function Q = M2Q(M)
	% Convert from rotation matrix to quaternion form
	% See: http://skal.planet-d.net/demo/matrixfaq.htm
	% _______________________________________________________________________
	% Copyright (C) 2008 Wellcome Trust Centre for Neuroimaging

	%
	% $Id: M2Q.m 1143 2008-02-07 19:33:33Z spm $


	d = diag(M(1:3,1:3));
	t = sum(d) + 1;
	if t>0.5
		s = sqrt(t)*2;
		Q = [(M(3,2)-M(2,3))/s (M(1,3)-M(3,1))/s (M(2,1)-M(1,2))/s 0.25*s]';
	else
		t = find(d==max(d));
		t = t(1);
		switch(t)
			case 1
				s = 2*sqrt(1 + M(1,1) - M(2,2) - M(3,3));
				Q = [0.25*s (M(1,2)+M(2,1))/s (M(3,1)+M(1,3))/s (M(3,2)-M(2,3))/s]';
			case 2
				s = 2*sqrt(1 + M(2,2) - M(1,1) - M(3,3));
				Q = [(M(1,2)+M(2,1))/s 0.25*s (M(2,3)+M(3,2))/s (M(1,3)-M(3,1))/s ]';
			case 3
				s = 2*sqrt(1 + M(3,3) - M(1,1) - M(2,2));
				Q = [(M(3,1)+M(1,3))/s (M(2,3)+M(3,2))/s 0.25*s (M(2,1)-M(1,2))/s]';
		end
	end
	if Q(4)<0, Q = -Q; end % w must be +ve
	Q(4) = [];
end
