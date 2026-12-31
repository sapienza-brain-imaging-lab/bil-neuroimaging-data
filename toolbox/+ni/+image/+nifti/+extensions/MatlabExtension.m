classdef MatlabExtension < ni.image.nifti.extensions.NiftiExtension
	properties (GetAccess = public, SetAccess = public)
		data(1,1)		struct
	end
	
	methods (Access = public)
		function this = MatlabExtension
			this = this@ni.image.nifti.extensions.NiftiExtension(40);
			this.code = "MATLAB";
		end
	end
	
	methods (Access = protected)
		function this = onLoad (this, inputStream, esize)
			siz = read(inputStream, 'int32', 1);
			assert(siz <= esize-4);
			dat = read(inputStream, 'uint8', siz);
			if siz < esize-4
				skip(inputStream, esize-4-siz);
			end
			
			fileName = tempname;
			FW = stream.writer(fileName + ".dat");
			write(FW, dat);
			clear FW

			movefile(fileName + ".dat", fileName + ".mat");
			this.data = load(fileName + ".mat");
			delete(fileName + ".mat");
		end
		
		function dat = onSave (this)
			fileName = tempname + ".mat";
			tmp = this.data;
			save(fileName, '-struct', 'tmp');		

			FR = stream.reader(fileName);
			dat = read(FR, 'uint8');
			delete(FR);
			delete(fileName);
			dat = [typecast(int32(length(dat)), 'uint8'), dat];
		end
	end
end
