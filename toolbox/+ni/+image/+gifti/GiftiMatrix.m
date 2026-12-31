classdef (HandleCompatible) GiftiMatrix
	properties (Access = public)
		header(1,1)			ni.image.gifti.GiftiHeader
	end
	
	properties (GetAccess = public, SetAccess = private)
		data
	end
	
	properties (Access = private)
		encodedData
		path
	end
	
	methods
		function this = GiftiMatrix (varargin)
			if nargin == 0
				this.data = data.buffer(1, datatype.Int32);
			elseif nargin == 1 && isa(varargin{1}, 'data')
				this.data = varargin{1};
			else
				this.data = data.view.DataView(varargin{:});
			end
			dt2gifti(this.data.dataType);
		end
		
		function flush (this)
			flush([this.data]);
		end
	end
	
	methods (Access = ?ni.image.gifti.GiftiFile, Static)
		function this = decode (xml, fileName)
			xml = getChildren(xml, "DataArray", "nonempty");
			this = repmat(ni.image.gifti.GiftiMatrix, size(xml));
			[this.path] = deal(fileparts(fileName));
			for i=1:length(this)
				this(i) = decodeOne(this(i), xml(i));
			end
		end
	end
	
	methods (Access = ?ni.image.gifti.GiftiFile)
		function [name, value] = encode (this)
			name = "DataArray";
			value = cell(size(this));
			for i=1:length(this)
				value{i} = encodeOne(this(i));
			end
		end
	end
	
	methods (Access = private)
		function this = decodeOne (this, xml)
			this.header = decode(this.header, xml);
			
			dims = getAttribute(xml, "Dimensionality", DataType="number");
			dims = getAttribute(xml, "Dim" + (0:(dims-1)), DataType="number");
			
			switch this.header.intent.code
				case ni.image.IntentType.POINTSET
					if length(dims) ~= 2 || dims(2) ~= 3
						error('ni:gifti:invalid', 'A GIFTI data array with a POINTSET intent must contain an N-by-3 array.');
					end
				case ni.image.IntentType.TRIANGLE
					if length(dims) ~= 2 || dims(2) ~= 3
						error('ni:gifti:invalid', 'A GIFTI data array with a TRIANGLE intent must contain an N-by-3 array.');
					end
				case ni.image.IntentType.NODE_INDEX
					if length(dims) ~= 1
						error('ni:gifti:invalid', 'A GIFTI data array with a NODE_INDEX intent must contain an N-by-1 array.');
					end
			end

			switch this.header.encoding
				case "ExternalFileBinary"
					this.encodedData = [];
				otherwise
					this.encodedData = getChildValue(xml, "Data", DataType="string");
			end
			
			dataType = gifti2dt(getAttribute(xml, "DataType", DataType="string"));
			this.data = data.cache(@(~)decodeDataMatrix(this, dims, dataType), dims, dataType); %#ok<PROPLC>
			if any(this.header.intent.code == [ni.image.IntentType.TRIANGLE, ni.image.IntentType.NODE_INDEX])
				this.data = scale(this.data, 1, 1);
			end
		end
		
		function S = encodeOne (this)
			S = encode(this.header);
		
			ddim = this.data.dim;
			j = find(ddim(2:end) ~= 1, 1, 'last');
			if isempty(j)
				ddim = ddim(1);
			else
				ddim = ddim(1:j+1);
			end
			S.Dimensionality_XmlAttribute = length(ddim);
			for j=1:length(ddim)
				S.("Dim" + (j-1) + "_XmlAttribute") = ddim(j);
			end
			S.DataType_XmlAttribute = dt2gifti(this.data.dataType);
			S.Data = encodeDataMatrix(this);
		end
		
		function dat = decodeDataMatrix (this, ddim, dataType)
			if this.header.transposed
				ddim = ddim(end:-1:1);
			end
			
			switch this.header.encoding
				case "ASCII"
					dat = reshape(apply(this.data.dataType, double(split(this.encodedData))), [ddim, 1]);
					
				case "Base64Binary"
					dat = reshape(typecast(matlab.net.base64decode(this.encodedData), dataType.type), [ddim, 1]);
					if this.header.endianness ~= io.constants.Endianness.Default
						dat = swapbytes(dat);
					end
					
				case 'GZipBase64Binary'
					dat = reshape(typecast(io.gzip.inflate(matlab.net.base64decode(this.encodedData)), dataType.type), [ddim, 1]);
					if this.header.endianness ~= io.constants.Endianness.Default
						dat = swapbytes(dat);
					end
					
				case 'ExternalFileBinary'
					S = stream.reader(fullfile(this.path, this.header.externalFileName));
					S.endianness = this.header.endianness;
					S.cursor = this.header.externalFileOffset;
					dat = read(S, dataType.type, ddim);
			end
			
			if ~isscalar(ddim) && this.header.transposed
				dat = permute(dat, length(ddim):-1:1);
			end
		end
		
		function dat = encodeDataMatrix (this)
			dat = value(this.data);
			if any(this.header.intent.code == [ni.image.IntentType.TRIANGLE, ni.image.IntentType.NODE_INDEX])
				dat = dat - 1;
			end
			if this.header.transposed
				dat = permute(dat, length(this.data.dim):-1:1);
			end
			dat = dat(:);
			
			switch this.header.encoding
				case "ASCII"
					% Ok
				case "Base64Binary"
					dat = matlab.net.base64encode(dat);
				case "GZipBase64Binary"
					dat = matlab.net.base64encode(io.gzip.deflate(dat));
				case "ExternalFileBinary"
					F = fullfile(this.path, this.header.externalFileName);
					fid = fopen(F, 'r+', lower(string(this.header.endianness)));
					fseek(fid, 0, 'eof');
					if ftell(fid) < this.header.externalFileOffset
						fwrite(fid, zeros(1, this.header.externalFileOffset - ftell(fid)), 'uint8');
					else
						fseek(fid, this.header.externalFileOffset, 'bof');
					end
					fwrite(fid, dat, this.data.dataType.type);
					fclose(fid);
					dat = [];
			end			
		end
	end
end

function dt = gifti2dt (dt)
	switch dt
		case "NIFTI_TYPE_UINT8"
			dt = datatype.Uint8;
		case "NIFTI_TYPE_INT32"
			dt = datatype.Int32;
		case "NIFTI_TYPE_FLOAT32"
			dt = datatype.Single;
		case "NIFTI_TYPE_FLOAT64"
			dt = datatype.Double;
		otherwise
			error('Invalid data type "%s". Must be NIFTI_TYPE_UINT8, NIFTI_TYPE_INT32, NIFTI_TYPE_FLOAT32, or NIFTI_TYPE_FLOAT64 for GIFTI.', dt);
	end
end

function dt = dt2gifti (dt)
	switch dt
		case datatype.Uint8
			dt = "NIFTI_TYPE_UINT8";
		case datatype.Int32
			dt = "NIFTI_TYPE_INT32";
		case datatype.Single
			dt = "NIFTI_TYPE_FLOAT32";
		case datatype.Double
			dt = "NIFTI_TYPE_FLOAT64";
		otherwise
			error('Invalid data type "%s". Must be Uint8, Int32, Single, or Double for GIFTI.', dt);
	end
end